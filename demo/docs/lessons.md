# Lessons from building the EVO64 demo

For anyone, person or agent, who changes this demo or builds another one. Each point cost time to learn.
Everything here comes from VICE 3.10. Nothing has been confirmed on real hardware yet.

## How to work

- **Get one minute right first.** Logo and soundtrack were reworked until they were approved, and only then did the
  rest of the show get a storyboard. The later scenes could reuse a look and a sound that already worked.
- **Show what the feature does.** One SID plays, then the other, then both. That explains Multi-SID better than text.
- **Look at the output.** Numbers said the first logo was fine; a picture showed it was blocky. Film the demo, tile the
  frames into one sheet and read it. Zoom in on anything odd.
- **Check the edges of the picture.** The scroller ended 60 pixels short of the right edge. It was visible in our own
  frames, but a user found it.
- **Delete old pictures before making new ones,** and stop when a build fails. Otherwise you will review the previous build.
- **Be suspicious of a pass.** `check_tune.py` once passed because the player was broken and played almost no notes. It
  now also requires a minimum number of notes.

## Traps in the machine

- **Code that switches in the cartridge ROM must not lie at `$8000-$bfff`.** Writing `$37` to `$01` replaces that memory
  with ROM, including the instruction being executed. The menu's restart crashed this way. `replay` now sits in low
  memory, guarded by `.errorif`.
- **Unpack from RAM.** The packed data expands underneath the cartridge ROM. Writes reach the RAM there, but reading back
  earlier output needs the ROM switched off.
- **The cartridge starts before the KERNAL sets anything up.** Set the CIA data direction registers yourself:
  `$dd02` for the VIC bank, `$dc02/$dc03` for the keyboard. Without `$dd02` the VIC stayed in bank 0 and showed garbage.
- **Guard memory areas with `.errorif`.** A longer song pushed the player's variables into the next block. KickAssembler
  reports overlapping code, but not overlapping virtual (variable) blocks.
- **A 16K cartridge hides BASIC,** so the demo cannot exit to it. The menu explains how to switch the cartridge off.

## Raster code for four video chips

- **Generate it at startup.** Lines have 63, 64 or 65 cycles. The demo measures the length and writes its own raster
  code to match, so one ROM serves PAL, NTSC, old NTSC and PAL-N.
- **Side borders:** the write to `$d016` that opens them lands on cycle 56 on all four chips.
- **Bad lines:** the finale turns the display off as the VIC passes line 48 and on again at line 49. That leaves no bad
  lines in the whole frame, so every line has the same timing.
- **Eight sprites leave 46 cycles per line** (47 on 65-cycle chips). Opening the border takes 12 of them. An odd cycle is
  absorbed by `inc $d016,x`, which takes 7 cycles instead of 6.
- **Sprite X positions left of the screen wrap differently:** subtract 8 on 63-cycle lines, nothing on the others.
- **Sprites at the right edge have two traps.** The VIC fetches sprite 0 at about X = 360 and each next sprite 16 pixels
  later. A sprite that is being drawn during its own fetch smears, so keep sprite 0 on the left and 7 on the right, and
  rotate their pointers rather than their positions. Sprites beyond X = 360 also appear one line early, with old data:
  give them the background colour until their first real line.
- **Eight expanded sprites are not enough for a full-width scroller,** as one is always being refilled. Wider letter
  spacing puts the gaps between the sprites into the gaps between the letters, which stretches the text to 378 pixels.
- **Newer VIC-II chips draw a grey dot at every colour write.** Do the writes beside the picture, and leave out writes
  that change nothing. Known leftover: in the finale the logo's gradient can shift by one line where the logo crosses
  the point at which its colours change.
- **Use cheap effects where you can.** The middle scenes are plain character graphics with one or two raster interrupts.
  They look rich and leave most of the CPU free.

## Fitting it into 16K

- The program is about 48K of memory image and packs to about 14K.
- Generate instead of storing: raster code, sprite copies, plasma characters and the mirrored half of the tube.
- Character sets instead of bitmaps, as most of the picture can be reused.
- The largest cost is code and song data, not graphics. Memory of finished scenes can be reused by later ones.

## Music

- **One beat clock drives music and pictures.** It adds a fraction of a beat per frame, scaled to the measured
  frame rate. Tempo is 125 BPM everywhere, and scenes are cued in beats, so transitions land on the beat.
- **Phrasing beats density.** Rests, a repeated motif, soft notes and a breakdown improved the tune more than extra notes.
- **Write SID 1 as a complete arrangement.** In mono only SID 1 is heard, so SID 2 may add but never carry the tune alone.
- **Check harmony by program.** Playing the tune in a 6502 emulator and comparing every note with key and chord finds
  clashes quickly. It cannot tell whether the tune is good: listen.
- **Filter settings differ** between the 6581 and the 8580. The demo detects each chip and offsets its cutoff separately.
- **Dual mono cannot be detected:** two SIDs at `$D400` look like one. The texts say "one SID or mono" for this reason.

## Testing with VICE

- **Never use `-sounddev dummy`.** It leaves the SIDs out, the demo falls back to mono, and every test silently covers
  the wrong case. `tools/vice.py` uses `-sounddev wav` writing to the null device.
- **Run without windows** (`-console`) and kill the whole process group. Killing only the launcher leaves emulators open.
- **`-jamaction 5` quits VICE when the CPU jams.** A closed monitor connection in a test therefore means: look for a crash.
- **Send the monitor one command at a time** and wait for its prompt. It drops commands that arrive together.
- **VICE has one SID model for all chips.** To hear a 6581 and an 8580 together, record both runs and combine the left
  channel of one with the right channel of the other.
- **Let it run through the restart.** The crash after the menu only appeared once a test ran for more than one loop.
- **Start at any scene:** `./build.sh :from=84 :state=9` starts at beat 84. `state` is one less than the scene's position
  in the scene list, so that the scene's setup still runs. Rebuild without arguments before you release.
- **Film in parallel.** `film.py` with `SKIP` captures one segment; several segments join without a gap.

## Before a release

1. Build without test arguments.
2. Run `check_boot.py`, `check_tune.py`, `check_tune.py --mono` and `check_keys.py`.
3. Run `stability.py` (also with address `6800`) and `smooth.py` on all four models. Expect one dropped frame in the
   whole show, as the finale starts.
4. Run `menu_tour.py` and film the show, then look at both.
5. Copy `build/evo64-demo.bin` to `evo64-demo.bin`, the image people download, and commit it.
6. Try it on real hardware.
