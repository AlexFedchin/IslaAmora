# Making animations from words

Words → Kimodo (movement) → `make.py` (her skeleton, loop, feet, hands) → `bake.py` → the game. The women's walks, sunbathing, water and piano clips and most of their standing are made this way (2026-12-27: 30 clips). What the library still gives (Mesh2Motion): folded arms, `idle-a`, jog, swimming, chair sitting, dancing, waving and the other short acts.

## A new clip, step by step
Let `py` be `tools/motion/kimodo-venv/Scripts/python` (only `gen.py` needs it; the rest runs with the ordinary `python`).

1. **Words.** Add a line to `dev/motion/prompts.txt`: `name | speed or - | seconds (10 at most) | takes | the words`.
2. **Takes.** `py dev/motion/gen.py --list dev/motion/prompts.txt name`. Eight takes (16 for a walk), 7 to 10 s each; several names in one call load the model once. Don't render at the same time: both become many times slower. Takes are kept in `tools/motion/takes/<name>/` (not in git; the words and the seed are, so they can be made again).
3. **Look.** `python dev/motion/look.py name` → `build/motion/name.jpg`: every take on her real body, time from left to right. `--eye x,y,z --mid height` moves the camera. For walks, `python dev/motion/take.py walk name` measures and ranks them first. Numbers find bad takes; only looking finds good ones.
4. **Finish.** Add a line to `dev/motion/clips.txt`: `clip | take seed | how` and run `python dev/motion/make.py clip`. It writes `dev/motion/clips/<clip>.npz` (in git). Look again: `python dev/motion/look.py --made clip`.
   If she touches the ground, a thing or herself, add the clip to `CONTACT` in `dev/motion/fit.py` first (see "One clip, six bodies"): `make.py` then also fits it to each woman.
5. **Measure** on all six: `python dev/motion/bodies.py clip` (or `fit.py clip` for a fitted one): knees that bend the wrong way, gaps to the ground, skin inside skin. Pictures from one side hide all three.
6. **Bake.** `python dev/anim/bake.py` puts it into `game/assets/anim/human.bin`, instead of an older clip of the same name.
7. **Use.** Play it with `motion.idle()`, `go()` or `act()`, or add it to `WAYS` in `woman.gd` (what each of them stands, walks and does).
8. **Check** in the game: `--selftest`; `audit.tscn --what=women` (distances to what she touches); a film (below).

How to finish a clip (all options are at the top of `make.py`):
| What | Line |
|---|---|
| walk | `walk side=7,tilt=18,turn=10,feet=3.5` (cm to the side, degrees of hip tilt and turn, cm between the feet) |
| standing | `loop feet`; `feet=13` if she stands too wide; `chin=8` if she looks up |
| hands on or behind her | `hands=<pose>` (or `right=`, `left=`): the hands go where that pose of `dev/anim/poses.py` has them |
| lying, sitting, in the water, at a thing | `base=<pose> move=0.8 stay=handL,handR,footL,footR`: the body rests on the pose, the take gives all movement, what touches something stays there |
| lying on her stomach | add `spine`: the model twists the parts of the spine against each other there, and they flip |
| lying still | `quiet=hips,thigh:0.06`: these joints get only that part of the take's movement (what she lies on doesn't move) |
| long, without repeating | several takes, `003+001+002`: one after the other, 20 s and more |
| a short act | `once feet` |

## One clip, six bodies
A clip is made on an average body. On a real one an arm is thicker or a hip lies elsewhere, so hands go in, backs hover and feet slide. `make.py` therefore keeps a small correction per woman (`fit_<who>` in the npz, `clip@who` in `human.bin`, applied in `Motion._sample`):
- `CONTACT` in `fit.py`: `ground` (the parts that lie on it), `touch` (`handR>head`), `keys` (moments that are fitted), `hold` (joints that stay), `floor=False` where there is no flat ground.
- Standing clips: `plant()` nails the feet to the ground on each body (they slid up to 8 cm before, now under 1).
- `hinge()` in `make.py`: a knee only bends backwards; the turn it can't make goes to the hip. `make.py` refuses a clip with a knee over 1° the wrong way.
- A correction is at most 0.6 radians. If it needs more, the pose in `poses.py` is wrong: draw that again.
- After a change to a woman's body or swimsuit: `python dev/motion/fit.py` shows what is left; `python dev/motion/fit.py --write bianca` fits only hers again (then `python dev/anim/bake.py`); `python dev/motion/make.py` fits all (about 10 minutes).
- Look at the result with `look.py --made clip --fit --who naomi`, from two sides.

`make.py` spreads snaps (a wrist or elbow that turns over in one frame) and refuses a clip that still jumps. Stills never show such jumps: a film does.

## When words are not enough: keyframes
Standing poses and walks come best from words alone. Lying, water and furniture don't: the model knows only a flat floor and sprawls or misreads them. Then a pose of `dev/anim/poses.py` (one small function each) is given as keyframes, in a sixth column of `prompts.txt`:
- `full=hug-knees:0,3,6`: at these seconds she is in that pose. `hands=`, `feet=`, `left=`, `right=`: only that part.
- `full=sit-rim^0.62:0,3,6`: lifted by 0.62 hip heights. Needed whenever legs hang below the seat, or the floor pushes them up.
- Hair needs keyframes for the hand (`right=`): from words alone the arm goes in front of the face and misses the hair.

So `poses.py` stays, as the source of keyframes and contacts; its own clips are no longer played where a made clip has the same name.

## In the game (`motion.gd`, `woman.gd`)
- 22 joints: hips, spine, mid, chest, neck, head, and on each side clavicle, arm, fore, hand, thigh, shin, foot, toe. All clips are baked with them.
- `Motion.made(clip)`: a made clip isn't corrected by `_easy()` (which loosens the library's stiff ones).
- `Motion.calm` (0 to 1): how much of the clip's own head movement is left out, because she is looking at something.
- `Motion.own`: whose corrections are used. `_gaze` in `woman.gd` leaves her head on her hand where it rests on it.
- The bust (`soft.gd`): a weight on a damped spring that follows the chest, on the models' own bones, at most 30 mm (about 12 up and down in a walk, 25 in a jog). The user asked for this after a first version half as strong. `RATE`, `DAMP`, `MOST` and `HOLD` (per outfit) set it; `soft_test.tscn` prints how far it moves.
- Fingers: Kimodo makes none. `HANDS` in `woman.gd` says which grip each clip has, `GRIPS` what a grip looks like; `_hands()` blends between them and moves them a little.
- Walks: `walk-<name>`, one for each woman, `walk-brisk` between it and `jog`. Stride and speed are fitted, so feet don't slide.

## Showing it
- `python dev/beside.py --film <commit before> <folder outside the project> [m_views]`: films the old and the new version from the same spots (`m_*` in `game/dev/beside.gd`) to `before/<view>.mp4` and `after/<view>.mp4`; `--again` films only the new version once more. Clean up only with `python dev/beside.py --clean <folder>`: the folder contains a link to the project's engine, and deleting it by hand deletes the engine.
- `python dev/film_page.py page.json <that folder> build/beside/<date>-<what>` builds the page with the pairs side by side (the texts: see the last `page.json` in `build/beside`). Publish the folder with `publish_files`.

## What was learned
- Hips show only against a still chest. More twist, or moving the whole body, doesn't look like hips. The user wants them to go **from side to side**, a bit more than a plain walk, not exaggerated.
- Legs close together: knees 11 cm apart, feet 3 to 5 cm, toes 2° out. Wide knees (17 cm) and toes out look masculine. `stance.py` measures it.
- "Graceful", "flirty" and "fashion model" walks bring narrow feet and 20° of hip tilt by themselves (a plain walk: 12 cm, 12°).
- Kimodo's body is broad, so elbows stand out: `arms()` brings the average in and keeps the swing.
- Never give Kimodo a heading for every frame: it holds the pelvis stiff. The path alone is enough.
- The same seed gives nearly the same movement for similar sentences: take other seeds for other women.
- One or two actions in a sentence; "a woman" and what she does, not only the mood.
- Loading prints that LoRA weights are "MISSING" and "newly initialized". Harmless: the result was compared with a clean load of both adapters and is the same.
- Lying: nearly still. Breathing and a small shift now and then is enough; a 6 s loop with a turning head is seen as repeating at once.
- The user found a knee bent backwards, a hand through the body and floating feet that one picture per clip had not shown: always all six, always two sides, always the numbers.
- Don't start `gen.py` from `tools/motion`: the folder `kimodo` there hides the package.

## What is installed (all in `tools/`, not in git)
| | Where | Notes |
|---|---|---|
| Kimodo, model SOMA-RP-v1.2 | `tools/motion/kimodo`, `kimodo-venv` | 1.2 to 1.5 GB of graphics memory. Code Apache 2.0; model NVIDIA Open Model License: commercial use allowed, NVIDIA claims no rights in what it makes |
| Llama 3 (reads the words) | the Hugging Face cache | 16 GB, only loaded for a new sentence. Another PC: accept its terms on huggingface.co, then `hf.exe auth login` in the venv |
| GCC (WinLibs 16.2) | `tools/motion/gcc` | only to build Kimodo's foot correction |
| Blender 5.2.6 LTS | `tools/blender` | portable. Opens the women; not needed by the steps above |
| Skills | `~/.claude/skills` | blender-core, -animation, -character-rigging, -export-pipelines (EL4CTEO, MIT); game-animation, game-asset-modeling (colinurbs, MIT; the header of both was invalid YAML and is quoted in the installed copy; their Babylon review tools are not installed) |

The antivirus re-signs HTTPS: `uv` needs `--system-certs`; the venv has a `sitecustomize.py` that uses the certificates of Windows (`truststore`).

**Cascadeur** is not installed: it needs an account, and its free licence is non-commercial and exports no FBX. Its text-to-motion is Kimodo on their server, for credits: the same model as here.

All six women have the same 102 bones (Character Creator 3; Isadora 4 more for a necklace and hair). `Motion.setup()` brings a clip to each one's proportions, the corrections do the rest.

## Not done yet
- Short acts (waving, a blown kiss, brushing hair back), dancing and chair sitting are still the library's. First tries: good: `blow-kiss` 002, `wave-shy` 002, `sit-down` 004; tame: `sway-dance`.
- Two people can't be generated together: hugs and kisses need her side by keyframes and the hands by `Woman.give`.
