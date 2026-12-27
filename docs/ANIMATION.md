# Making animations from words

Words → Kimodo (movement) → `take.py` (her skeleton, loop, feet, arms, measuring) → Godot. State on 2026-12-27: the whole way works; Meta's Llama 3, which reads the words, was approved and downloaded for this PC (another PC: accept its terms on huggingface.co, then `hf.exe auth login` in the venv). Nothing in the game plays the new clips so far; `flow.bin` is read only by the test scene.

## Commands
```
tools/motion/kimodo-venv/Scripts/python dev/motion/gen.py walk-soft "A woman walks forward slowly ..." --speed 0.95 --samples 12
python dev/motion/take.py walk walk-soft --keep 4 --out game/assets/anim/flow.bin
python dev/hidden.py engine:res://dev/flow.tscn --out=<folder> --who=freya --from=front      # left: now in the game, right: new
```
`gen.py --list dev/motion/prompts.txt [names]` makes everything in that file. `take.py loop|once` is for clips on the spot.
`--blank` instead of a sentence needs no text encoder. `take.py` prints what it measured on all six bodies and ranks the takes by `WANT`. The numbers find bad takes; they don't prove good ones: always look.

## What is installed (all in `tools/`, not in git)
| | Where | Notes |
|---|---|---|
| Kimodo, model SOMA-RP-v1.2 | `tools/motion/kimodo`, `kimodo-venv` | 1.2 to 1.5 GB of graphics memory, 7 to 10 s a take on the RTX 3070 Ti. Code Apache 2.0; model NVIDIA Open Model License: commercial use allowed, NVIDIA claims no rights in what it makes |
| GCC (WinLibs 16.2) | `tools/motion/gcc` | only to build Kimodo's foot correction |
| Blender 5.2.6 LTS | `tools/blender` | portable. Opens the women; not needed by the steps above |
| Skills | `~/.claude/skills` | blender-core, -animation, -character-rigging, -export-pipelines (EL4CTEO, MIT); game-animation, game-asset-modeling (colinurbs, MIT; the header of both was invalid YAML and is quoted in the installed copy; their Babylon review tools are not installed) |

The antivirus re-signs HTTPS: `uv` needs `--system-certs`; the venv has a `sitecustomize.py` that uses the certificates of Windows (`truststore`).

## The rigs
All six women have the same 102 bones (Character Creator 3; Isadora 4 more for a necklace and hair), three bones in every finger, twist bones, no clips of their own. One clip fits all; `Motion.setup()` fits it to each one's proportions.
The game moves only 19 joints. Shoulders, the middle of the spine and the fingers never move. The new clips have 23 (`mid`, `clavL`, `clavR` and the rest).

## What was learned
- Never give Kimodo a heading for every frame: it holds the pelvis stiff (hip turn under 1°). The path alone is enough.
- Its body is broad: elbows stand out. `arms()` brings the average in and keeps the swing.
- It makes no finger movement (30 joints; fingers are filled in). Hands need our own layer.
- `carry()` sets hips and legs. Hip movement shows only against a still chest: moving the whole body, or twisting the pelvis more, doesn't look like hips. Wide knees (17 cm) and toes out look masculine; 11 cm, feet 5 cm apart and toes 2° out don't. `stance.py` measures it.
- The words work. "Graceful", "flirty" and "fashion model" walks come with feet 2 to 4 cm apart and 20° of hip tilt by themselves (a plain walk: 12 cm, 12°). Shaped with `--carry side=7,tilt=18,turn=10,feet=3.5`; the defaults are for plain takes and would flatten these.
- The same seed gives nearly the same walk for similar sentences: take other seeds for other women.
- First tries (2026-12-27): good: blow-kiss 002, wave-shy 002, sit-down 004. Not good: hair-back and idle-hair (the arm goes in front of the face, the hand misses the hair), idle-shift (hardly moves), sway-dance (tame).
- 10 seconds at most for a sentence; one or two actions in each; say "a person" or "a woman" and describe the movement, not the mood alone.
- The walk Freya, Naomi and Isadora have now (`walk-female`) measures 13 cm of sway, 35° of hip turn and 29 cm/s of sliding feet; the new one 3 cm, 7° and 7 cm/s. These are measured without the game's own foot planting.

## What is missing
1. **Cascadeur** is not installed. It needs an account; the free licence is non-commercial (preparing a commercial game counts) and saves only `.casc`, no FBX. Its text-to-motion is Kimodo on their server, for credits: the same model as here.

## Next
1. With words: the walk again, 12 to 20 takes for each woman's character, looked at in motion.
2. 23 joints in the game (`Motion`, `woman.gd`; the old clips baked again with them), fingers with poses and small movement, blending between them.
3. Several clips for one thing (`WAYS`), a walk of more than one stride.
4. Then: standing and shifting weight, sitting down and up, crossing legs, hair, waving, a blown kiss, turning, dancing. Two people (hugs) can't be generated together: her side by keyframes, the hands by `give`.
