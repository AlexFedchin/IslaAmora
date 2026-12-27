"""Write CREDITS.md and game/data/credits.txt (the end titles) from the lists the fetch scripts keep. Only what the game uses."""
import json, pathlib, re
R = pathlib.Path(__file__).resolve().parents[1]; J = lambda p: json.loads((R / p).read_text("utf-8"))
used = {p.stem for p in (R / "game/assets/m").glob("*.glb")}
code = "".join(p.read_text("utf-8") for p in (R / "game/scripts").glob("*.gd")) + (R / "game/data/island.json").read_text("utf-8")
models = sorted((v for k, v in J("dev/models/info.json").items() if k in used), key=lambda v: v["title"].lower())
cast, sounds, music = J("dev/people/credits.json"), sorted(J("dev/audio/freesound.json").values(), key=lambda v: v["name"].lower()), J("dev/music/credits.json")
tex = sorted({p.name.split("_")[0] for p in (R / "game/assets/tex").iterdir() if p.suffix in (".jpg", ".png")})
c = lambda s: re.sub(r"\s+", " ", s.replace("|", "/")).strip()
T = lambda rows: "| Title | Author | Licence | Link |\n|---|---|---|---|\n" + "\n".join("| " + " | ".join(map(c, r)) + " |" for r in rows)
row = lambda v, k="title": (v[k], v["author"], v["licence"].replace("CC Attribution", "CC BY 4.0").replace("CC0 Public Domain", "CC0"), v["url"])
FONTS = [("Italiana", "Santiago Orozco"), ("Jost", "Owen Earl (indestructible type*)"), ("Cormorant Garamond", "Christian Thalmann (Catharsis Fonts)"), ("Caveat", "Pablo Impallari")]
md = f"""# Credits

Isla Amora is built on the generous work of many people. Everything here is used under the licence given.

## The cast (Sketchfab)

The six women are assembled from these models: faces, hair and bodies from the first group, dresses from the garment models. They were combined, refitted, recoloured, given new facial shapes and exported again (`dev/people/build.py`). They are fictional characters.

{T([row(v) for v in cast])}

## 3D models (Sketchfab)

Most were simplified and had their textures reduced.

{T([row(v) for v in models])}

## Music

All by Kevin MacLeod (incompetech.com), licensed under Creative Commons: By Attribution 4.0 (http://creativecommons.org/licenses/by/4.0/). Loudness was adjusted and some pieces were shortened.

{T([(m[1], m[2], m[3], m[4]) for m in {x[1]: x for x in music}.values()])}

## Sounds (Freesound)

Trimmed, looped and levelled.

{T([row(v, 'name') for v in sounds])}

## Textures

[ambientCG](https://ambientcg.com) (CC0): {', '.join(tex)}.

## Animations

[Mesh2Motion](https://mesh2motion.org) (CC0), retargeted.

The women's walks and most of their poses in motion were made from written descriptions with [Kimodo](https://github.com/nv-tlabs/kimodo) (NVIDIA; code Apache 2.0, model SOMA-RP-v1.2 under the NVIDIA Open Model License). The model itself is not part of the game.

## Fonts (SIL Open Font Licence 1.1)

{chr(10).join(f'- {a}, by {b}' for a, b in FONTS)}

## Voices

Every spoken line was generated with VoxCPM2 (OpenBMB, Apache 2.0) from voices designed with Qwen3-TTS (Alibaba, Apache 2.0). No real person's voice was used.

## Faces

Lips and faces follow the recordings. They were worked out with [Audio2Face-3D](https://github.com/NVIDIA/Audio2Face-3D) (NVIDIA; network v2.3.1-Claire under the NVIDIA Open Model License). The network itself is not part of the game.

## Engine

[Godot Engine](https://godotengine.org) 4.7 (MIT licence).
"""
(R / "CREDITS.md").write_text(md, "utf-8", newline="\n")
P = lambda rows: "\n".join(f"{c(r[0])}  ·  {c(r[1])}  ·  {c(r[2])}" for r in rows)
txt = f"""# Isla Amora
Seven days, six women, one Lantern Night

# Music
{chr(10).join(dict.fromkeys(m[1] for m in music))}
Kevin MacLeod (incompetech.com)
Licensed under Creative Commons: By Attribution 4.0
creativecommons.org/licenses/by/4.0

# The cast is built from
{P([row(v) for v in cast])}

# Models
{P([row(v) for v in models])}

# Sounds
{P([row(v, 'name') for v in sounds])}

# Textures
ambientCG.com  ·  CC0

# Animations
Mesh2Motion  ·  CC0
Kimodo  ·  NVIDIA  ·  NVIDIA Open Model License

# Fonts
{chr(10).join(f'{a}  ·  {b}  ·  OFL 1.1' for a, b in FONTS)}

# Voices
Generated with VoxCPM2 and Qwen3-TTS. No real person's voice was used.

# Faces
Lip movement worked out with NVIDIA Audio2Face-3D

# Engine
Godot Engine  ·  MIT licence  ·  godotengine.org

All the characters are fictional adults.

# Thank you
for spending seven days on the island.
"""
(R / "game/data/credits.txt").write_text(txt, "utf-8", newline="\n")
print(len(models), "models,", len(cast), "cast sources,", len(sounds), "sounds,", len(music), "tracks,", len(tex), "textures;", {v["licence"] for v in models + cast + sounds})
missing = used - set(J("dev/models/info.json")) - {"marisol", "freya", "scarlett", "naomi", "isadora", "bianca"}
print("not credited:", missing or "none")
