# EVO64 Demo

A 16K cartridge demo for the EVO64's onboard multi-ROM, written in 6510 assembly.
It detects the video chip (PAL, NTSC, old NTSC, PAL-N) and the SIDs it is running on.

**Status:** the opening sequence works, with a dual-SID soundtrack. Further parts and the menu are still to come.

## Build

You need Python 3, Java and [KickAssembler](http://theweb.dk/KickAssembler).

    KICKASS=/path/to/KickAss.jar ./build.sh

This writes `build/evo64-demo.bin`, a raw 16K image for one of the EVO64's 16K cartridge slots.
To watch it in [VICE](https://vice-emu.sourceforge.io/) with two SIDs:

    x64sc -sidextra 1 -sid2address 0xD420 -cart16 build/evo64-demo.bin

## Test tools

Set `VICE_BIN` to your `x64sc` (3.10 or later) if it is not on your PATH. The tools run VICE without a window.

| Tool | Purpose |
|---|---|
| `tools/stability.py ntsc` | Checks that the raster code starts on the same cycle every frame |
| `tools/shots.py out ntsc 3,8,12` | Screenshots at given times, in emulated seconds |
| `tools/check_boot.py` | Checks that the cartridge unpacks to exactly the assembled program |
| `tools/check_tune.py` | Plays the tune in a 6502 emulator and checks every note against key and chord, `--mono` for one SID (needs `pip install py65`) |
| `tools/budget.py ntsc` | Measures the CPU cycles each scene uses per frame |
| `tools/record.py out.wav c64c` | Records the soundtrack (needs ffmpeg) |
| `tools/film.py out.mp4 c64c 640` | Records every frame to a video (needs ffmpeg) |

Models: `c64c` (PAL), `ntsc`, `oldntsc`, `drean`.

## How it works

`src/main.asm` generates its raster code at startup for the line length it measures. Each line sets the
border, background and one mode register. Spare cycles copy the next frame's values into the code.

`src/music.asm` is the music player and the tune, with patterns written as text. It follows the same beat clock
as the pictures, so the tempo is 125 BPM on PAL and NTSC. SID 1 is a complete arrangement for mono machines, where
it also plays the theme;
SID 2 adds the lead, chords and echo, and doubles kick and bass, when a stereo pair is detected.

`tools/pack.py` compresses the program and `src/cart.asm` unpacks it.

`src/logo.txt` is the logo as editable pixel art, with the symbols explained in `tools/mklogo.py`. The letters are
characters; 32 multiplexed hires sprites on top add the edge smoothing, the line dithering that blends white, cyan
and light blue, the bevel, and the drop shadow of the 64. While they show, the raster code skips the lines around the logo. It was drawn from the EVO64 brand fonts (Conthrax and
MicrogrammaD). The fonts are licensed separately, so they are not included and are not needed to build.
