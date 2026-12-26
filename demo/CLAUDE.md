# EVO64 demo: notes for agents

Read `docs/lessons.md` before changing anything, and `README.md` for the build and the test tools.

- The cartridge is 16384 bytes. The build prints how many are used.
- Every change must work on `c64c`, `ntsc`, `oldntsc` and `drean`, with one SID and with two.
- Run VICE through `tools/vice.py`: no windows, no leftover processes, SIDs emulated.
- Film the result and look at it before calling it done.
- Scratch files go in `work/`, which git ignores. Never commit fonts, recordings or personal paths.
- The menu texts are instructions customers follow. Check them against `../documentation/`.
