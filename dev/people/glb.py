"""Small GLB reader and writer (numpy only)."""
import io, json, struct
import numpy as np
CT = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

class Glb:
    def __init__(self, path):
        d = open(path, "rb").read(); n = struct.unpack("<I", d[12:16])[0]
        self.j = json.loads(d[20:20 + n]); self.b = d[20 + n + 8:]; j = self.j
        self.nodes = j["nodes"]; self.par = {c: i for i, nd in enumerate(self.nodes) for c in nd.get("children", [])}
        self._w = {}
    def acc(self, i):
        a = self.j["accessors"][i]; n = NC[a["type"]]; dt = np.dtype(CT[a["componentType"]]); c = a["count"]
        if "bufferView" in a:
            v = self.j["bufferViews"][a["bufferView"]]; o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0)
            if st and st != n * dt.itemsize:
                raw = np.frombuffer(self.b, "u1", st * (c - 1) + n * dt.itemsize, o)
                x = np.lib.stride_tricks.as_strided(raw, (c, n * dt.itemsize), (st, 1)).copy().view(dt).reshape(c, n)
            else:
                x = np.frombuffer(self.b, dt, c * n, o).reshape(c, n).copy()
        else:
            x = np.zeros((c, n), dt)
        if "sparse" in a:
            s = a["sparse"]; k = s["count"]; vi = self.j["bufferViews"][s["indices"]["bufferView"]]; vv = self.j["bufferViews"][s["values"]["bufferView"]]
            ix = np.frombuffer(self.b, CT[s["indices"]["componentType"]], k, vi.get("byteOffset", 0) + s["indices"].get("byteOffset", 0))
            x[ix] = np.frombuffer(self.b, dt, k * n, vv.get("byteOffset", 0) + s["values"].get("byteOffset", 0)).reshape(k, n)
        if a.get("normalized"):
            x = x.astype("f4") / {1: 255.0, 2: 65535.0}[dt.itemsize]
        return x if n > 1 else x[:, 0]
    def local(self, i):
        nd = self.nodes[i]
        if "matrix" in nd: return np.array(nd["matrix"], float).reshape(4, 4).T
        x, y, z, w = nd.get("rotation", [0, 0, 0, 1]); m = np.eye(4)
        m[:3, :3] = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]]) * np.array(nd.get("scale", [1, 1, 1]))
        m[:3, 3] = nd.get("translation", [0, 0, 0]); return m
    def world(self, i):
        if i not in self._w: self._w[i] = (self.world(self.par[i]) if i in self.par else np.eye(4)) @ self.local(i)
        return self._w[i]
    def image(self, texinfo):
        from PIL import Image
        if not texinfo: return None
        t = self.j["textures"][texinfo["index"]]; s = t.get("source", t.get("extensions", {}).get("EXT_texture_webp", {}).get("source"))
        v = self.j["bufferViews"][self.j["images"][s]["bufferView"]]; o = v.get("byteOffset", 0)
        im = Image.open(io.BytesIO(self.b[o:o + v["byteLength"]])); im.load(); return im
    def meshes(self):
        """Every primitive: dict(name, mat, v, n, uv, f, node, skin, j, w, targets())"""
        for ni, nd in enumerate(self.nodes):
            if "mesh" not in nd: continue
            m = self.j["meshes"][nd["mesh"]]
            for p in m["primitives"]:
                if p.get("mode", 4) != 4: continue
                a = p["attributes"]; v = self.acc(a["POSITION"]).astype(float)
                r = {"name": m.get("name") or nd.get("name") or "", "v": v, "node": ni, "skin": nd.get("skin"), "prim": p, "matid": p.get("material"),
                     "mat": self.j["materials"][p["material"]]["name"] if "material" in p else "",
                     "n": self.acc(a["NORMAL"]).astype(float) if "NORMAL" in a else None,
                     "uv": self.acc(a["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in a else np.zeros((len(v), 2)),
                     "f": self.acc(p["indices"]).astype(int).reshape(-1, 3) if "indices" in p else np.arange(len(v)).reshape(-1, 3)}
                if "JOINTS_0" in a: r["j"] = self.acc(a["JOINTS_0"]).astype(int); r["w"] = self.acc(a["WEIGHTS_0"]).astype(float)
                yield r
    def target(self, r, k):
        t = r["prim"].get("targets", []); return self.acc(t[k]["POSITION"]).astype(float) if k < len(t) and "POSITION" in t[k] else None

class Writer:
    def __init__(self):
        self.j = {"asset": {"version": "2.0", "generator": "Isla Amora dev/people"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "Root", "children": []}],
                  "meshes": [], "materials": [], "textures": [], "images": [], "samplers": [{"magFilter": 9729, "minFilter": 9987}], "accessors": [], "bufferViews": [], "buffers": [{}]}
        self.b = bytearray(); self._im = {}
    def view(self, data, target=None):
        self.b += b"\0" * (-len(self.b) % 4); v = {"buffer": 0, "byteOffset": len(self.b), "byteLength": len(data)}
        if target: v["target"] = target
        self.b += data; self.j["bufferViews"].append(v); return len(self.j["bufferViews"]) - 1
    def acc(self, a, typ, ct, target=None, mm=False):
        a = np.asarray(a, dtype=CT[ct]); e = {"bufferView": self.view(a.tobytes(), target), "componentType": ct, "count": len(a), "type": typ}
        if mm: e["min"] = a.min(0).tolist(); e["max"] = a.max(0).tolist()
        self.j["accessors"].append(e); return len(self.j["accessors"]) - 1
    def tex(self, im, key, size=1024, alpha=False, q=90):
        if im is None: return None
        if key in self._im: return {"index": self._im[key]}
        im = im.convert("RGBA" if alpha else "RGB")
        if max(im.size) > size: im.thumbnail((size, size))
        o = io.BytesIO(); im.save(o, "PNG" if alpha else "JPEG", **({} if alpha else {"quality": q}))
        h = hash(o.getvalue())                              # the same picture under another name
        if h in self._im: self._im[key] = self._im[h]; return {"index": self._im[h]}
        self.j["images"].append({"name": key, "mimeType": "image/png" if alpha else "image/jpeg", "bufferView": self.view(o.getvalue())})
        self.j["textures"].append({"sampler": 0, "source": len(self.j["images"]) - 1}); self._im[key] = self._im[h] = len(self.j["textures"]) - 1
        return {"index": self._im[key]}
    def material(self, name, **k):
        for i, m in enumerate(self.j["materials"]):         # nor the same material twice
            if m["name"].rstrip("0123456789") == name.rstrip("0123456789") and {**m, "name": 0} == {**k, "name": 0}: return i
        self.j["materials"].append({"name": name, **k}); return len(self.j["materials"]) - 1
    def save(self, path):
        self.b += b"\0" * (-len(self.b) % 4); self.j["buffers"][0]["byteLength"] = len(self.b)
        s = json.dumps(self.j, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4)
        open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(s) + len(self.b)) + struct.pack("<II", len(s), 0x4E4F534A) + s + struct.pack("<II", len(self.b), 0x004E4942) + bytes(self.b))

def thin(path):
    """Blend shapes stored as only the points they move (sparse accessors): the same model in a smaller file."""
    g = Glb(path); j = g.j; n = len(j["bufferViews"]); data = {i: bytes(g.b[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]) for i, v in enumerate(j["bufferViews"])}
    def view(b): data[len(j["bufferViews"])] = b; j["bufferViews"].append({"buffer": 0, "byteLength": len(b)}); return len(j["bufferViews"]) - 1
    seen = set()
    for t, k in [(t, k) for m in j["meshes"] for p in m["primitives"] for t in p.get("targets", []) for k in t]:
        i = t[k]; a = j["accessors"][i]
        if i in seen or "sparse" in a: continue
        seen.add(i); x = g.acc(i); on = np.flatnonzero(np.abs(x).max(1) > (1e-3 if k == "NORMAL" else 1e-5))
        if len(on) * 16 > len(x) * 12 * .8: continue
        if not len(on): on = np.array([0])
        a.pop("bufferView", None); a.pop("byteOffset", None); y = x[on].astype("<f4"); a["sparse"] = {"count": len(on), "indices": {"bufferView": view(on.astype("<u4").tobytes()), "componentType": 5125}, "values": {"bufferView": view(y.tobytes())}}
        if "min" in a: a["min"] = np.minimum(y.min(0), 0).tolist(); a["max"] = np.maximum(y.max(0), 0).tolist()
    us = [(a, "bufferView") for a in j["accessors"] if "bufferView" in a] + [(x, "bufferView") for x in j["images"]] + [(a["sparse"][k], "bufferView") for a in j["accessors"] if "sparse" in a for k in ("indices", "values")]
    used = sorted({d[k] for d, k in us}); at = {o: i for i, o in enumerate(used)}; out = bytearray(); views = []
    for d, k in us: d[k] = at[d[k]]
    for o in used: out += b"\0" * (-len(out) % 4); v = dict(j["bufferViews"][o], byteOffset=len(out)); out += data[o]; views.append(v)
    j["bufferViews"] = views; w = Writer.__new__(Writer); w.j, w.b = j, out; w.save(path)
