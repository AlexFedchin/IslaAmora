"""Look up title, author and licence of the cast's sources -> dev/people/credits.json (Sketchfab's public API)."""
import json, pathlib, urllib.request
U = """a2fce1ee0c694542866724d6e47116ba baba4b0b710745ceabfea9a9aede7f42 e604d0b19f2f44c08f58bacad2ed03d8 b31b024797194829af4637fbfb6838b7 9ef7dbea47854f49b496e8c0a8332157
07eebda99199441fbefd9a3f988d4165 05c240d89fb34089ad6491ba9499ad0c dc424fece6a04cbb9964aee2aa5de599 64c3083ddca64be88b6d73fd7e8efed2 3544d49251d2465f96e84b62b0734391
1f48479adea649fb8d519a9669e5e1ba 6a5344cc03664742b3fba7d7ccb1ec51 1f77c65b1542428f89b10f538b771ce4 f5c6fcf2cf80427bb8e101a39bb35dbe""".split()
out = []
for u in U:
    d = json.load(urllib.request.urlopen(f"https://api.sketchfab.com/v3/models/{u}", timeout=60))
    out.append({"title": d["name"], "author": d["user"]["displayName"], "licence": (d.get("license") or {}).get("label", "?"), "url": d["viewerUrl"]}); print(out[-1])
(pathlib.Path(__file__).parent / "credits.json").write_text(json.dumps(out, indent=1, ensure_ascii=False), "utf8")
