# Game Boy development

## Regression tests

Run `make test` from the repository root. The tests run on Linux and macOS
without an emulator or the music converters.

- `make test-sound` uses Ruby and RGBDS (tested with 1.0.4) to assemble and
  link the sound engine with all 64 combinations of feature flags.
- `make test-cues` uses a C compiler and Python 3 to check xm2cues against
  the three D-pad Hero cue files and exercise empty and malformed modules.

CI also runs `scripts/ci/check-music.sh` on Linux and macOS. It regenerates
the tracked Game Boy song includes, builds the demos in temporary directories,
checks the startup delay, note cuts and noise, and plays the standalone and
multi-track GBS files with Game Music Emu. It verifies Mixcart controls,
timing, playback against standalone builds, and custom ROM and GBS playlists.

To repeat these checks locally, use a clean checkout with the Game Boy
build tools below, activate a Python environment with PyBoy and NumPy,
and install Game Music Emu. If Python cannot find it, set `LIBGME` to the
shared library path. Run the script from the repository root. It regenerates
`song.inc` in disposable copies and checks it against the tracked files.

## How to build the projects

### Game Boy

- Install rgbds: https://rgbds.gbdev.io/ (tested on version: 0.9.1)
- Clone the repository https://github.com/khansen/xm2nes/, check out the `xm2gb` branch, build and install the `xm2gb` tool
- In a project folder (e.g., `music/super-mario-land/`), run `make`

Some projects use the [WLA-DX assembler](https://github.com/vhelin/wla-dx)
(tested with 10.8). Regenerating their music includes requires Ruby and
`lib/gb/tools/generate_wla_song.rb` to convert RGBDS data directives to
WLA syntax. Ruby is also required for GBS and Mixcart builds.

Use `make gbs` in a Game Boy music directory for a standalone sound file.
See [GBS builds](lib/gb/README.md#gbs-builds) for metadata and batch builds.

Build [Mixcart](music/mixcart/) with `make -C music/mixcart`. The output is
`music/mixcart/build/Mixcart.gb`. For a multi-track sound file, run
`make -C music/mixcart gbs` to create `music/mixcart/build/Mixcart.gbs`.

### Game Boy Advance

- Install `arm-none-eabi-gcc`. On Mac, you can get it via Homebrew: `brew install --cask gcc-arm-embedded`
- Clone the repository https://github.com/khansen/xm2nes/, check out the `xm2gba` branch, build and install the `xm2gba` tool
- In a project folder (e.g., `music/bob-omb-battlefield-gba-v2/`), run `make`
- Use a script like [header.py](https://github.com/Ankeraout/minimal-gba-project/blob/master/header.py) to fix the
  checksum of the ROM file.

## Video recordings

To see the projects in action, visit https://www.youtube.com/notube4me

## Articles

- [The process of porting an NES sound engine to Game Boy](https://github.com/khansen/gbdev/blob/master/articles/porting-nes-sound-engine/index.md)
- [Porting a Game Boy sound engine to Game Boy Advance](https://github.com/khansen/gbdev/blob/master/articles/porting-gameboy-sound-engine/index.md)
- [Implementing an audio mixer for Game Boy Advance](https://github.com/khansen/gbdev/blob/master/articles/implementing-gba-sound-mixer/index.md)
- [Porting a Game Boy sound engine to Game Gear](https://github.com/khansen/gbdev/blob/master/articles/porting-gameboy-sound-engine-to-gamegear/index.md)

## A selection of useful resources

- https://gbdev.io/pandocs/: Comprehensive technical reference
- https://github.com/vinheim3/tetris-gb-disasm/: Comprehensive disassembly of Tetris
- https://rgbds.gbdev.io/docs/master/gbz80.7: CPU opcode reference
- https://gbdev.gg8.se/wiki
- https://github.com/tbsp/simple-gb-asm-examples
- https://gbdev.io/gb-asm-tutorial/
- https://github.com/ahrnbom/gbapfomgd: Game Boy Assembly Programming for the Modern Game Developer
- https://16-bits.org/ft2.php: FastTracker II clone
- https://openmpt.org: OpenMPT is a powerful audio application that makes writing music fun, easy and efficient

