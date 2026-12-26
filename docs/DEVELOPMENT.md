# How Isla Amora is built

Godot 4.7.2, GDScript, Forward+. Everything starts in `game/scripts/main.gd`. The world, the villa and the interface are built in code; `game/assets` holds models, textures, sounds, voices, fonts.

## Scripts (`game/scripts`)
| File | What |
|---|---|
| `main.gd` | loading, then title; `Game.main` |
| `game.gd` (autoload `Game`) | rules and state `Game.s`: day, hour, money, charm, aff(ection), hearts, bag, letters, quests, messages, memories, flags. Modes: `load title play talk mini menu`. Events, schedules, heart scenes, gifts, saves |
| `story.gd` (`Game.story`) | reads and plays `data/story/*.txt`; the format is explained at its top |
| `ui.gd` (`Game.ui`) | clock, prompts, toasts, dialogue, choices, fades, day cards |
| `kit.gd` (`Kit`) | the look: colours, fonts, `label panel button icon vbox hbox full` |
| `menu.gd` (`Menu`) | loading, title, pause, settings, saves, phone, shop, credits |
| `mini_*.gd` | minigames |
| `player.gd`, `woman.gd`, `motion.gd` | you, the women, their movement. `WAYS` in `woman.gd`: how each of them stands and walks |
| `face.gd` | their faces: moods, short reactions, each one's own habits (`HER`), and the lip tracks |
| `world.gd`, `villa.gd`, `places.gd`, `life.gd`, `build.gd`, `props.gd`, `mats.gd`, `flame.gd` | the island |
| `sfx.gd` (`Sfx`), `voice.gd` (`Voice`), `settings.gd` (`Settings`) | sound, speech, options |
| `selftest.gd` | tests |

## Minigames
`extends Control`, `signal done(score: float)` (0..1), `func start(args: Dictionary)`: `who` (a woman's id or ""), `level` 1-3, `demo` true: plays itself well, for pictures. The 3D picture stays visible behind it. Called with `await Game.play_mini(kind, args)`.

## Testing (never shows a window, never makes a sound)
- `bash dev/check.sh` parses every script.
- `engine/Godot_*console.exe --headless --path game -- --selftest` plays the story with random choices.
- The same with `--fixed-fps 60` before `--path` and `--selftest --walk` walks every path, up to everything that can be used, and out of the water, with the real controls. Run it after moving furniture or walls.
- `game/dev/input_test.gd` plays the menus, conversations and minigames with real key presses and clicks (how to run it is at its top). Run it after changing `ui.gd`, `menu*.gd` or a minigame: the self-test doesn't press buttons.
- Godot 4.7.2 may crash while quitting after a long run; the `[test]` line printed before that counts.
- `python dev/hidden.py --shots=C:/abs/folder --what=menus` (or `minis`, `mini:dance`, `scene:marisol_2,scene:ev7` for story scenes) takes pictures; the log is `dev/hidden.log` (set `IA_LOG` to use another). `python dev/tile.py <folder> <out.jpg>` puts them on one sheet.
- `--what=mark:<mark>:<who or all>[:hour],…` photographs a place in use, once from your eyes and once from the side.
- `python dev/hidden.py engine:res://dev/talk.tscn --out=…` takes close-ups: `--moods=`, `--react=`, or while she speaks. `python dev/sheet.py <folder> <out.jpg>` puts pictures side by side.
- `python dev/hidden.py engine:res://dev/view.tscn --out=…` photographs places, `res://dev/cast.tscn` the women.
- Before/after pages: `dev/beside.py`, `dev/beside_page.py`, `game/dev/beside.gd`; the steps are in `CLAUDE.md`.

## Making things
- Island: `python dev/world/island.py`. People: `python dev/people/build.py`. Props: `dev/models/`. Sounds: `dev/audio/`. Music: `dev/music/`. Phone portraits: `cast.tscn` with `--dress=day --faces=smile --hour=8.6 --sea=1`, cropped to `assets/ui/face_<id>.jpg`.
- Voices (VoxCPM2, 8 GB GPU, nothing else on it): `voice/record.sh 1` records what is missing, `voice/stop.sh` stops it, `python voice/bake_vo.py pick` chooses the best takes with Whisper and writes `assets/vo`. A line is found by a hash of speaker and text: change the text and it has to be recorded again.
- Lips: after `pick`, run `<voxcpm venv>/python voice/lips.py`. It listens to each new recording with NVIDIA's Audio2Face-3D (the claire network, on the processor, about 5 s a line) and writes 52 face movements at 30 pictures a second into `assets/lips.bin`. The network is downloaded to `tools/a2f/v2` (not in git). Nothing is animated by hand.
- Faces: `python dev/people/faces.py [who]` gives the heads their expressions again (the 52 ARKit ones and our own). Swimsuits: `dev/people/swim.py` cuts them from her own body, so that they always fit; `faces.py` runs it too.
- Poses no library has (sunbathing, floating, arms on the pool's edge, hands behind her back): `dev/anim/poses.py`, one small function each; `bake.py` adds them.
- Release: `powershell -File dev/release/build.ps1` makes `build/IslaAmora/IslaAmora.exe`, a zip and an installer. Test it hidden: `IA_EXE=build/IslaAmora/game/IslaAmoraGame.exe python dev/hidden.py`.

### Days, places and swimming (`game.gd`, `build.gd`)
- `EVENTS`: what happens on each day, in order. `soft`: may be missed, and is over two hours later.
- A kiss in a swim or night scene stays an `almost_<who>_n` until her fifth heart: the first kiss belongs to that scene.
- `PLANS`: where someone is on certain days (sunbathing, laps), before the usual `SCHED`. A fifth value is a flag it needs.
- `mark(name, at, yaw, clip, you, more)`: `more` can hold `wear` ("swim"), `seat` (how much lower you sit), `laps` (two ends of a swim), `far` (how far away you can talk to her), `face`.
- `<who>_swim` is her own swim, the first time you ask; `<who>_again` later ones; `<who>_wet_1..` what she says in passing in her swimsuit. `night_<who>` follows salsa night with whoever is closest. `over_*` with `who=a,b` is what two of them say to each other when you're near.
- Whoever is in the water is filmed at the face (`Story.near`). Keep it like that.

### Dresses when sitting
`dev/people/drape.py` simulates each dress from standing to sitting while the women are built and stores the result as the blend shape `sit`; `woman.gd` turns it on whenever she plays `sitting-idle`. If you change that clip or the `KNEES` angles, change them in both files and rebuild (`python dev/people/build.py`, about 4 minutes for each woman; needs numpy and scipy).
