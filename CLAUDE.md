# Isla Amora: project rules

A first-person 3D romance game made with Godot 4.7. The design is in `docs/DESIGN.md`; how it is built is in `docs/DEVELOPMENT.md`.

## Content line (fixed)
- Everyone the player can flirt with is an adult; their age is stated in the game (25 or older).
- Flirty, sensual, romantic, teasing: yes. Nudity, sexual acts or sexualised camera work, shown or described: no. Intimate scenes end on a kiss or a look, then fade to black.
- Consent is part of the writing: a "no" is respected, and pushing costs affection.

## Git
- Commit after every finished change, on `main`. Push only if a remote named `origin` exists.
- Never commit secrets. Keep large downloads and generated files out of git (see `.gitignore`).
- No single file over 95 MB (GitHub's limit is 100 MB).

## Delegation (saves tokens)
The main session plans, decides, debugs, reviews and commits. Use the agents in `.claude/agents/` without asking:
- `scout` (Haiku): questions that need more than about 300 lines of reading.
- `tester` (Sonnet): checks that need several runs or more than about six images.
- `model-scout` (Sonnet): every Sketchfab search.
- `builder` (Sonnet): large or repetitive edits that can be fully specified.

Rules:
- Do it yourself if it takes one or two small tool calls, or if explaining it is as long as doing it.
- Never repeat an agent's work to check it. Review the diff, or the one image or line that matters.
- Give each agent the goal, the files and how to tell it's done.
- Run independent agents in parallel in the background. Never run two that edit the same files.
- If an agent fails twice, do it yourself.
- Subagents never commit or push; this overrides the Git section.
- Look at several screenshots as one sheet (`python dev/contact.py <folder>`), and open full size only where detail matters.

## Models and textures
- Take models from Sketchfab (CC0 or CC BY only; check the licence of each). Model something yourself only if you can't find it. The villa itself is built in code.
- The variable is `SKETCHFAB_TOKEN`. Never print or commit it.
- Use real PBR textures from ambientCG for everything built in code.
- Credit what you add in `CREDITS.md` (`python dev/credits.py`).

## Sounds and music
- Freesound API key: the variable `FREESOUND_KEY`. Never print or commit it. Use only the API; don't scrape the site.
  If the shell doesn't have it: `powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('FREESOUND_KEY','User')"`.
- More recordings: the user's SFX library in `F:/Музыка/SFX` (Sonniss zips). Don't synthesize a sound unless no real one exists.
- Use real music found online (CC0 / CC BY), not AI-generated: warm, tropical, sensual.

## Testing
- Run every game test so that the user can't see or hear anything: no window, no sound.
- Logic: run Godot with `--headless`, with `-- --selftest` after it.
- Screenshots: `python dev/hidden.py --shots=<absolute folder>`. Headless Godot can't render images, so this runs the game on a hidden Windows desktop with audio off.
- Never launch `Play.cmd` or the game normally to test.

## Before/after page (after every visual change)
After every change the player can see, make an artifact page with before/after sliders of real screenshots, and give the user the link.
1. Views (camera, hour, people) are in `game/dev/beside.gd`: add one for each changed thing.
2. `python dev/beside.py <commit before the change> <folder outside the project> [view,view]` photographs both versions from the same spots.
3. Save the pairs as `<id>-before.jpg` and `<id>-after.jpg` (same size, cropped at most, never retouched). Write a `page.json` with intro, foot and views (id, title, text, before, after, `half` for two in a row; `gallery` for a set of faces; the last one is `build/beside/2026-12-26-details.json`).
4. `python dev/beside_page.py page.json <pictures> build/beside/<date>`, then publish that folder as a new artifact with `publish_files`.
5. Look at every pair first: nobody cut off or standing in furniture, no closed eyes, and the texts say only what the pictures show.

## Animations
- New ones are made from words with Kimodo, on this PC and free: `prompts.txt` → `gen.py` → `look.py` → `clips.txt` + `make.py` → `python dev/anim/bake.py`, all in `dev/motion/`. Read `docs/ANIMATION.md` first: every step, option and lesson is there.
- Style: feminine, sensual, natural, never exaggerated. Hips go from side to side over a still chest, legs close together. Never masculine (wide knees, toes out).
- Each woman has her own: never give all six the same clip.
- Look at every clip on her real body, still and in motion, from two sides, before it goes into the game. Then measure it on all six: `python dev/motion/bodies.py <clip>` (knees, ground, skin inside skin).
- The before/after page for movement has videos: `python dev/beside.py --film <commit before> <folder outside the project> [m_views]`, then `dev/film_page.py`.
- Library clips (Mesh2Motion, CC0): add the name to `dev/anim/clips.txt`, run `python dev/anim/bake.py`. Play any clip with `motion.idle()`, `go()` or `act()` (`motion.gd`).

## The player's reports
- F8 in the game saves a report (screenshot, state, the user's words) in `logs/reports/`. When the user mentions a report or a problem in the game, run `python dev/logs.py` first.
- `--view <folder>` gives the command that photographs the same spot again.
- As soon as a report is fixed, mark it: `python dev/logs.py --fix <folder>... "what was done"`. `--all` lists the fixed ones too.

## The player's plays
- The game writes down every play by itself in `logs/plays/` (Settings > Testing > Play log). When the user says they played, or that something was unclear, run `python dev/plays.py last` before asking anything: signs of trouble first, then the whole story. `--sheet` makes sheets of its pictures; look at the ones round each sign.
- It stays on this computer: never commit it or put it on a page.

## Adding models
1. Add a name and Sketchfab uid to `dev/models/list_villa.txt`.
2. `python dev/models/fetch.py`, then `python dev/models/process.py`, then `play.ps1 -ImportOnly`. Sketchfab allows about 15 downloads every few minutes.
3. Look at it, place it, then run `python dev/credits.py`.
