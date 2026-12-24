# Game Boy development

## Regression tests

Run `make test` from the repository root. The tests run on Linux and macOS
without an emulator or the music converters.

- `make test-sound` uses Ruby and RGBDS to check all sound engine flag
  combinations.
- `make test-cues` uses a C compiler and Python 3 to check `xm2cues`
  against D-Pad Hero cues and malformed inputs.

[CI](.github/workflows/ci.yml) also checks music builds, playback and
custom playlists. To run the [music checks](scripts/ci/check-music.sh)
locally, use a clean checkout with the [Game Boy build tools](#game-boy)
and Game Music Emu installed. Activate a Python environment with PyBoy and
NumPy and run `scripts/ci/check-music.sh` from the repository root. Set
`LIBGME` to the shared library path if Python cannot find it.

## How to build the projects

### Game Boy

- Install [RGBDS](https://rgbds.gbdev.io/).
- Install [xm2gb](https://github.com/khansen/xm2nes/tree/xm2gb) 5.0.1 or newer.
- In a project folder (e.g., `music/super-mario-land/`), run `make`.

Some projects use the [WLA-DX assembler](https://github.com/vhelin/wla-dx).
See the [CI build script](scripts/ci/build-music-tools.sh) for tested tool versions.
Install Ruby to regenerate Game Boy songs or build GBS files and Mixcart.

Use `make gbs` in a Game Boy music directory for a standalone sound file.
See [GBS builds](lib/gb/README.md#gbs-builds) for metadata and batch builds.

Build [Mixcart](music/mixcart/) with `make -C music/mixcart`. The output is
`music/mixcart/build/Mixcart.gb`. For a multi-track sound file, run
`make -C music/mixcart gbs` to create `music/mixcart/build/Mixcart.gbs`.

### Game Gear and Master System

Use WLA-DX with `wla-z80` and `wlalink`. To regenerate songs, build
`xm2gb` from the [converter repository](https://github.com/khansen/xm2nes)
and install it under its branch name, `xm2gb-wla-dx` for Game Gear or
`xm2gb-wla-dx-nextgen` for Master System. You can also specify the
executable with `make XM2GB=/path/to/converter`.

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

