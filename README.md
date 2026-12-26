# Isla Amora

**Seven days, six women, one Lantern Night.** A first-person romance set on a private tropical island, made with Godot 4.7.

You step off a boat with a card written in green ink, no signature. Up the hill there's a glass villa. In it, in the sea and behind the bar are six grown women who each got the same card, and who each came here to get away from something. You have a week to flirt, dance, get caught in a storm, read somebody else's love letters, and decide whose lantern you're going to light.

## What's in it

- **Six romances**, each with five scenes from first look to first kiss: a surf teacher, a marine biologist, a rock singer in hiding, a photographer, the owner of the villa, and her little sister behind the bar (ages 26 to 34).
- **Over 1,200 spoken lines**, acted, with lips and faces that follow every word.
- **Three ways to charm**: bold, sincere and teasing. Everyone falls for something different, and practice opens golden answers.
- **The Look**: hold her gaze, if you can.
- **Pool, beach and lagoon**: a pool party, a beach day, and a swim with each of them that tells you something she hasn't told the others.
- **Six evenings**: a toast, Never Have I Ever by the fire, falling stars, salsa night, a storm by candlelight, Lantern Night.
- **Five minigames**: salsa, cocktails, a photo walk, constellations and a song.
- **A mystery**: seven letters from 1961, a lighthouse, and whoever sent the cards.
- **Side quests**, gifts, a phone full of messages, photos you take yourself, and **nine endings**.
- An open island with day and night, weather, volumetric light, swimming, a lagoon, a lighthouse and a parrot called Lawyer.

It's for adults, and it's flirty, not explicit: nobody undresses, scenes end on a kiss and fade out, and a "no" is always taken seriously.

## Play

**The finished game:** get `IslaAmora-…-Windows.zip` or the installer from the releases, and start `IslaAmora.exe`. (To make them yourself, see below.)

**From this repository (Windows):**
1. Download [Godot 4.7.2 standard, 64 bit](https://godotengine.org/download/archive/) and unpack both `.exe` files into a folder called `engine`.
2. Double-click `Play.cmd`. The first start prepares models and textures and takes a few minutes.

You need a graphics card with Vulkan. It runs at 1080p "High" on an RTX 3070 Ti; Settings has lower presets.

| Key | |
|---|---|
| W A S D, mouse, Shift | walk, look, run |
| Space | jump, swim up, next line |
| E | talk, use, pick up |
| 1-9 or click | choose an answer |
| Tab | phone: hearts, map, journal, messages, photos, bag |
| P | stop time and take a picture |
| Esc | pause |

## Build the .exe

```
powershell -ExecutionPolicy Bypass -File dev/release/build.ps1
```

This needs the Godot 4.7.2 export templates (in the editor: Editor, Manage Export Templates). It writes `build/IslaAmora/IslaAmora.exe`, a zip, and, if Inno Setup 6 is installed, an installer.

## How it's put together

| Folder | |
|---|---|
| `game/` | the Godot project; the island, the villa and the interface are built in code |
| `game/data/story/` | everything anyone says, as plain text files |
| `dev/` | tools that prepared the models, animations, sounds and the island |
| `voice/` | how the voices were designed and recorded |
| `docs/` | [the design](docs/DESIGN.md) and [how it works](docs/DEVELOPMENT.md) |

## Credits

Models, music, sounds and textures come from many generous people. They are all listed, with licences, in [CREDITS.md](CREDITS.md). Check those licences before you reuse any of the assets.
