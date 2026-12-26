# EVO64 Demo

![Six scenes from the demo](../image-gallery/EVO64-Demo.png)

A 16K cartridge demo for the EVO64's onboard multi-ROM, written in 6510 assembly.
It detects the video chip (PAL, NTSC, old NTSC, PAL-N) and the SIDs it is running on.

The show runs for about two minutes: opening, ClearVideo64, Multi-SID, Multi-ROM, tube preamps and finale. It ends in
a menu that explains each feature, with a listening test for the SIDs and flat test pictures for tuning ClearVideo64.
Any key or the fire button (port 2) skips to the menu. After a minute without input the show starts again.

**Status:** complete in VICE on PAL, NTSC, old NTSC and PAL-N. Not yet tested on real hardware.

## Just want to run it?

Download [`evo64-demo.bin`](evo64-demo.bin). You do not need to build anything. It is a raw 16K cartridge image
without a header, for one of the 16K cartridge slots in your EVO64's EPROM. The
[ROM Management guide](../documentation/EVO64%20ROM%20Management.pdf) shows how to add images to the EPROM and select them.

It has not been tested on real hardware yet, so keep a copy of your current EPROM contents. For the full soundtrack,
set the SIDs to stereo.

## Build it yourself

You need Python 3, Java and [KickAssembler](http://theweb.dk/KickAssembler).

    KICKASS=/path/to/KickAss.jar ./build.sh

This writes `build/evo64-demo.bin`, a raw 16K image for one of the EVO64's 16K cartridge slots.
To watch it in [VICE](https://vice-emu.sourceforge.io/) with two SIDs:

    x64sc -sidextra 1 -sid2address 0xD420 -cart16 build/evo64-demo.bin

To start at a later scene while you work on it, see "Testing with VICE" in [docs/lessons.md](docs/lessons.md).

## Test tools

Set `VICE_BIN` to your `x64sc` (3.10 or later) if it is not on your PATH. The tools run VICE without a window.

| Tool | Purpose |
|---|---|
| `tools/stability.py ntsc` | Checks that the raster code starts on the same cycle every frame |
| `tools/shots.py out ntsc 3,8,12` | Screenshots at given times, in emulated seconds |
| `tools/check_boot.py` | Checks that the cartridge unpacks to exactly the assembled program |
| `tools/check_tune.py` | Plays the tune in a 6502 emulator and checks every note against key and chord, `--mono` for one SID (needs `pip install py65`) |
| `tools/check_keys.py` | Checks the keyboard and joystick code in a 6502 emulator (needs `pip install py65`) |
| `tools/smooth.py ntsc 60` | Counts dropped frames per scene, on through the menu and the restart |
| `tools/menu_tour.py ntsc out` | Opens every menu page and takes screenshots |
| `tools/budget.py ntsc` | Measures the CPU cycles each scene uses per frame |
| `tools/record.py out.wav c64c` | Records the soundtrack (needs ffmpeg) |
| `tools/film.py out.mp4 c64c 640` | Records every frame to a video (needs ffmpeg) |

Models: `c64c` (PAL), `ntsc`, `oldntsc`, `drean`.

## Join in

Read the code, borrow from it, change it. Bug reports, ideas and pull requests are welcome, and so are reports from
real machines: which VIC-II, which SIDs, what you saw and heard. [docs/lessons.md](docs/lessons.md) collects what we
learned, including the traps.

## How it works

`src/main.asm` generates its raster code at startup for the line length it measures. Each line sets the
border, background and one mode register. Spare cycles copy the next frame's values into the code.

`src/music.asm` is the music player and the tune, with patterns written as text. It follows the same beat clock
as the pictures, so the tempo is 125 BPM on PAL and NTSC. SID 1 is a complete arrangement for mono machines, where
it also plays the theme;
SID 2 adds the lead, chords and echo, and doubles kick and bass, when a stereo pair is detected.

`src/scenes.asm` holds the scenes between the opening and the finale. They use character graphics and leave most of
the CPU free. `src/finale.asm` generates a raster routine that opens the side borders for the logo and the scroller.
`src/menu.asm` is the menu. The list of cues near the top of `src/main.asm` sets when each scene starts, in beats.

`tools/pack.py` compresses the program and `src/cart.asm` unpacks it.

`src/logo.txt` is the logo as editable pixel art, with the symbols explained in `tools/mklogo.py`. The letters are
characters; 32 multiplexed hires sprites on top add the edge smoothing, the line dithering that blends white, cyan
and light blue, the bevel, and the drop shadow of the 64. While they show, the raster code skips the lines around the logo. It was drawn from the EVO64 brand fonts (Conthrax and
MicrogrammaD). The fonts are licensed separately, so they are not included and are not needed to build.
