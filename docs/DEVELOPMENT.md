# How Isla Amora is built

Godot 4.7.2, GDScript, Forward+. Everything starts in `game/scripts/main.gd`. The world, the villa and the interface are built in code; `game/assets` holds models, textures, sounds, voices, fonts.

## Scripts (`game/scripts`)
| File | What |
|---|---|
| `main.gd` | loading, then title; `Game.main` |
| `game.gd` (autoload `Game`) | rules and state `Game.s`: day, hour, charm, aff(ection), hearts, bag, letters, quests, messages, memories, flags. Modes: `load title play talk mini menu`. Events, schedules, heart scenes, gifts, saves |
| `story.gd` (`Game.story`) | reads and plays `data/story/*.txt`; the format is explained at its top |
| `heat.gd` (`Game.heat`) | what an answer is worth, who knows, the invitation of the day, texts, The Look, leaning in, women who walk up to you, the storm search. Its words are in `data/story/heat.txt`. `user://book.json` keeps what stays between weeks: best scores, scenes seen, last ending |
| `moments.gd` (`Game.moments`) | what you do alone: sitting (mode `sit`), skipping stones, the stakes, wild flowers, Lawyer, the red door and its list |
| `guide.gd` (`Game.guide`) | hints: `show("id")` puts one in the queue, `explain("id")` waits until it has been read (before something that needs your hands at once). Once per game, words in `WORDS`; `_watch()` sees what happens for the first time |
| `hands.gd` (`Game.hands`) | your arms (model `fpsarms`, posed by `Arm.pose`) and hers in them (`Woman.give`) |
| `ski.gd`, `photo.gd`, `pad.gd` | the jet ski, photo mode (P), the controller (`Pad.key("E")` gives the name of the button to show) |
| `ui.gd` (`Game.ui`) | clock, prompts, toasts, dialogue, choices, fades, day cards |
| `kit.gd` (`Kit`) | the look: colours, fonts, `label panel button icon vbox hbox full` |
| `menu.gd` (`Menu`) | loading, title, pause, settings, saves, phone, kiosk, how to play, credits |
| `mini_*.gd` | minigames |
| `player.gd`, `woman.gd`, `motion.gd`, `soft.gd` | you, the women, their movement, the soft bust. `WAYS` in `woman.gd`: how each of them stands and walks |
| `face.gd` | their faces: moods, short reactions, each one's own habits (`HER`), and the lip tracks |
| `world.gd`, `villa.gd`, `places.gd`, `nooks.gd`, `life.gd`, `build.gd`, `props.gd`, `mats.gd`, `flame.gd` | the island |
| `reports.gd` (autoload `Reports`) | F8: the player writes what is wrong; saves a picture, everybody's state, the last 160 events and the end of Godot's log to `logs/reports/` (read them with `dev/logs.py`; in a build without that folder: the user data folder) |
| `playlog.gd` (autoload `PlayLog`) | the play log: everything that goes through `Reports.note()`, where you are, where you get stuck, keys that do nothing, stutters, errors and a small picture now and then, in `logs/plays/<start>/`. Read it with `dev/plays.py` |
| `dev.gd` (`DevMode`) | developer mode: Settings > Testing > Developer mode, then F3 flies through everything. The keys are on the screen while you fly |
| `sfx.gd` (`Sfx`), `voice.gd` (`Voice`), `settings.gd` (`Settings`) | sound, speech, options |
| `selftest.gd` | tests |

## Minigames
`extends Control`, `signal done(score: float)` (0..1), `func start(args: Dictionary)`: `who` (a woman's id or ""), `level` 1-3, `demo` true: plays itself well, for pictures. The 3D picture stays visible behind it. Called with `await Game.play_mini(kind, args)`.

## Testing (never shows a window, never makes a sound)
- `bash dev/check.sh` parses every script.
- `engine/Godot_*console.exe --headless --path game -- --selftest` plays the story with random choices.
- The same with `--fixed-fps 60` before `--path` and `--selftest --walk` walks every path, up to everything that can be used, and out of the water, with the real controls. Run it after moving furniture or walls.
- `game/dev/input_test.gd` plays the menus, conversations and minigames with real key presses and clicks (how to run it is at its top; `--t=fly` is developer mode, `--t=reports` the F8 form). Run it after changing `ui.gd`, `menu*.gd` or a minigame: the self-test doesn't press buttons.
- Godot 4.7.2 may crash while quitting after a long run; the `[test]` line printed before that counts.
- `python dev/hidden.py --shots=C:/abs/folder --what=menus` (or `minis`, `mini:dance`, `scene:marisol_2,scene:ev7` for story scenes) takes pictures; the log is `dev/hidden.log` (set `IA_LOG` to use another). `python dev/tile.py <folder> <out.jpg>` puts them on one sheet.
- `--what=quiet` does everything in `moments.gd` with real key presses.
- `--what=mark:<mark>:<who or all>[:hour],…` photographs a place in use, once from your eyes and once from the side.
- `python dev/hidden.py engine:res://dev/talk.tscn --out=…` takes close-ups: `--moods=`, `--react=`, or while she speaks (`--sea=1`: with the sea behind her). `python dev/sheet.py <folder> <out.jpg>` puts pictures side by side.
- `python dev/hidden.py engine:res://dev/view.tscn --out=…` photographs places, `res://dev/cast.tscn` the women.
- `python dev/hidden.py "engine:res://dev/audit.tscn" --what=float,overlap,plants,women` measures the whole island: things in the air, things through each other, plants lifted, under water or inside something, and how far each part of a woman's body is from what she sits, lies or leans on. Read it with `grep "\[audit\]"` in the log. `--only=<marks>`, `--who=<id>`. What it finds is a hint, not a verdict: lamps hang and yachts float.
- Flicker: `python dev/hidden.py "engine:res://dev/audit.tscn" --what=dump --to=<folder>` writes every triangle of the island with the script line that made it, then `python dev/world/clash.py <folder>` lists visible faces of different materials that lie in the same plane, with both lines (5 minutes). Keep such faces 2 mm apart; `put()` does it by itself for what stands on something.
- `python dev/hidden.py "engine:res://dev/look.tscn" --list=<list.json> --out=<folder>` photographs any spots or marks; the format is at the top of `look.gd`. Look at night too: that is when a model that shines by itself shows.
- `hidden.py` stops at once if a script doesn't compile, instead of waiting for a game that never starts.
- Before/after pages: `dev/beside.py`, `dev/beside_page.py`, `game/dev/beside.gd`; the steps are in `CLAUDE.md`.

## Making things
- Island: `python dev/world/island.py`. People: `python dev/people/build.py`. Props: `dev/models/`. Sounds: `dev/audio/`. Music: `dev/music/`. Phone portraits: `cast.tscn` with `--dress=day --faces=smile --hour=8.6 --sea=1`, cropped to `assets/ui/face_<id>.jpg`.
- Voices (VoxCPM2, 8 GB GPU, nothing else on it): `voice/record.sh 1` records what is missing, `voice/stop.sh` stops it, `python voice/bake_vo.py pick` chooses the best takes with Whisper and writes `assets/vo`. A line is found by a hash of speaker and text: change the text and it has to be recorded again.
- Lips: after `pick`, run `<voxcpm venv>/python voice/lips.py`. It listens to each new recording with NVIDIA's Audio2Face-3D (the claire network, on the processor, about 5 s a line) and writes 52 face movements at 30 pictures a second into `assets/lips.bin`. The network is downloaded to `tools/a2f/v2` (not in git). Nothing is animated by hand.
- Faces: `python dev/people/faces.py [who]` gives the heads their expressions again (the 52 ARKit ones and our own). Swimsuits: `python dev/people/swim.py [who]` (1.5 minutes each; `faces.py` and `build.py` run it too) sews a small string bikini over each woman's own body: a pattern of smooth edges, cloth pulled taut with her body in the way, hems, tunnels, strings, rings and bows. Cut and colours are one line per woman in `SUITS`; each parameter is explained above it.
  - Safety: `must()` is what always has to be covered. The suit is let out until it covers that with 6 mm to spare, otherwise nothing is written. Skin under the cloth is taken out and an opaque lining put there. Change the outline, never the check.
  - After a change look at all six up close (`cast.tscn` with `--dress=swim --near=0.26 --aim=1.3`, then `0.95`), standing, walking and sitting (`hug-knees`, `lean-hands`), then run `dev/motion/fit.py`.
  - What went wrong before: edges that follow the skin's triangles (zigzag); skin refined in other steps than the form the cloth lies on (sawtooth at the hem); weights from the nearest skin where cloth spans a crease (the edge tears), so there they flow through the cloth; too much of the pelvis in the panel between the legs (`still`: it sticks out when she sits).
  - Drawn-up knees: bones alone leave the seat and the panel hanging below the thighs. Skin and cloth have three blend shapes for it, `tuck` (both knees) and `tuckL`, `tuckR` (one), computed in the poses `hug-knees` and `lean-hands`; `woman.gd` blends them in with the angle of the thighs (from 60° to 130°). New cuts get them by themselves.
- Bianca is moulded, not downloaded: `dev/people/mould.py` turns `vera.glb` (animatable) into her with the face of `fl_tank.glb` (florah), both in `tools/sketchfab/chars/` (links in `CREDITS.md`), and grows her hair: `grow()` combs strips over her head from a parting. `build.py`, `faces.py` and `swim.py` do it by themselves (`mould=True` in `CAST`). `figure()` is her figure, `paint()` her colours; after changing `wrap()` delete `tools/sketchfab/chars/bianca_face.npz`. `snug` in `CAST` takes a dress in where it stands off her; `wear` puts on clothes of another woman on the same base body, point for point (`carry()`), which fits far better than a dress from elsewhere.
- Animations from words: `docs/ANIMATION.md`. The finished clips are in `dev/motion/clips`; `python dev/anim/bake.py` puts them into the game. `dev/anim/poses.py` holds the poses used as keyframes and contacts.
- After moving a building: `--what=clear` in `audit.tscn` writes the footprints to `dev/world/built.json`, then run `island.py`, so that no plant grows through it. `island.py` puts plants on the finished ground and leaves out those in the water, on paths and in buildings.
- On a slope: `lay()` in `build.gd` is `put()` that leans as the ground does (benches, driftwood); `_old_wall()` in `nooks.gd` makes a whole wall from the scan, which is only the front of one. A scan that brings its own ground: cut the thing out with `CROP` in `dev/models/crop.py`; `process.py` does the rest.
- Grass on the lawns: `lawn.gd` lays out squares of blades wherever the island's mask says lawn, in four kinds (many fine blades close by, fewer and wider ones farther off; `SPANS` sets the distances for each quality), and `grass.gdshader` gives them height, wind and colour. `lawn.gdshaderinc` is the colour that blades and ground share. After anything on a lawn was moved: `python dev/hidden.py engine:res://dev/audit.tscn --what=lawn` writes `data/lawn.bin`, the places where no blade may stand. On High it costs about 2 ms a frame (RTX 3070 Ti, 1080p).
- Quiet places (`nooks.gd`): `sit(id, at, yaw, title)` makes a seat; what you think there is the scene `sit_<id>` in `data/story/quiet.txt`, else the one for the hour. `after(flag, node)` shows a thing once the story has set that flag, `before(flag, node)` until then, `_lamp_after` does it for light; `! house` in a scene brings the old house up to date. `look.tscn` takes `"flags": [...]` to photograph it at any stage.
- Animals that stay in one place: `Life._stay()` measures them by their bones, because their meshes lie about their size.
- Models: `Props` puts them on y = 0 by their real points (`true_bounds.py` for whole models, measured on loading when only parts are used) and gives scans without shading a normal material.
- A model that comes out black or wrong: `Props.FIX` gives parts of it another colour, roughness or metal. A textured material that calls itself pure metal without a metal texture is treated as not metal.
- Large surfaces never repeat: use `Mats.wild(...)` (`surface.gdshader`) for walls, floors and rock, and `wild.gdshaderinc` in a shader of your own. It lays the texture in patches, each shifted by its own amount. Tiles and boards that must line up keep an ordinary material.
- Eyes have `eye.gdshader` (`EYES` in `woman.gd`: where the iris is in each one's picture), teeth and mouth `mouth.gdshader` (`_mouth()` paints the shadow of the lips in). Separate eyebrows (Marisol, Freya) are the mesh `brows`, made by `faces.py`; they follow the forehead.
- Moods (`MOODS` in `face.gd`): look at all six after a change. Too much jaw, both brows up or wide eyes is what turns creepy.
- The guitar: `_fit_guitar()` rests it against her own mesh, `_play()` then puts both hands on it with `_reach()` after the pose is done.
- Light: `World.lamp()` for the light, `glow()` for a bulb's material, `World.halo()` for the soft shine around it; `lantern_at()`, `string_lights()` and `bollard()` do all three. Bloom is weak by day and full at night (`light_lamps()`).
- Release: `powershell -File dev/release/build.ps1` makes `build/IslaAmora/IslaAmora.exe`, a zip and an installer. Test it hidden: `IA_EXE=build/IslaAmora/game/IslaAmoraGame.exe python dev/hidden.py`.

### Days, places and swimming (`game.gd`, `build.gd`)
- `EVENTS`: what happens on each day, in order. `soft`: may be missed, and is over two hours later.
- A kiss in a swim or night scene stays an `almost_<who>_n` until her fifth heart: the first kiss belongs to that scene.
- `PLANS`: where someone is on certain days (sunbathing, laps), before the usual `SCHED`. A fifth value is a flag it needs.
- `mark(name, at, yaw, clip, you, more)`: `more` can hold `wear` ("swim"), `seat` (how much lower you sit), `laps` (two ends of a swim), `far` (how far away you can talk to her), `face`.
- On a seat: `down` in `more` is 0.555 − (height of the seat − height of the mark), and the front edge of the seat is at most 6 cm ahead of the mark, or her calves go through it. Lying poses follow the slope (`_lie()`), standing feet find the ground one by one (`_plant()`); `BARE` flattens the bare feet of the two bodies made for heels.
- `<who>_swim` is her own swim, the first time you ask; `<who>_again` later ones; `<who>_wet_1..` what she says in passing in her swimsuit. `night_<who>` follows salsa night with whoever is closest. `over_*` with `who=a,b` is what two of them say to each other when you're near.
- Whoever is in the water is filmed at the face (`Story.near`). Keep it like that.

### Risk (`heat.gd`)
- `Heat.landing()` decides what a tagged answer is worth. Only bold lines in `_chat_` and `_flirt_` scenes can miss, before two hearts and with somebody who doesn't like them, and only when the option's body is nothing but her reply, because the reply is then replaced by `<who>_miss_<tag>`. Everywhere else it changes the affection a little.
- In the story files: `! timed 7` gives the next choice a clock and `? silent |` says what happens when it runs out; `! hold who`, `! hair who`, `! search`, `! chosen who`; `-> after_*` goes to the scene of whoever is closest; tests `free who` and `rumour who`.
- A `! kiss` you step back from ends its answer there: what follows was written for a kiss.
- Nobody can be flirted with who has been lied to (`lied_<who>`), until `sorry_<who>` goes well.
- Pictures of all of it: `--shots=<folder> --what=heat` (or `heat:hold`, `heat:ski`, ... see `selftest.gd`). With real keys: `input_test.gd --t=heat`.
- Bianca's and Isadora's hair is drawn by `hair.gdshader` (the solid strands) and `hair_soft.gdshader` (their ends); `HAIR` in `woman.gd` has the colour. Bianca's is made by `grow()` in `mould.py`.

### The play log and hints
- `Reports.note("what", {...})` is all it takes to log something new: it goes into the F8 reports and the play log. Give new mechanics one, and a line in `dev/plays.py` if it deserves better words.
- Tests don't write a play log. `--diary=<folder>` makes any of them do it: `python dev/hidden.py --shots=<folder> --what=menus --diary=<folder>`.
- A new mechanic also gets a hint in `guide.gd` (two short sentences, keys in braces) and stays out of days that already have something new.
- `python dev/hidden.py engine:res://dev/screens.tscn --out=<folder>` photographs the HUD, her menu, hints and The Look; it also runs in older versions, for the before/after page.

### Dresses when sitting
`dev/people/drape.py` simulates each dress from standing to sitting while the women are built and stores the result as the blend shape `sit`; `woman.gd` turns it on whenever she plays `sitting-idle`. If you change that clip or the `KNEES` angles, change them in both files and rebuild (`python dev/people/build.py`, about 4 minutes for each woman; needs numpy and scipy).
