# Mixcart for Game Boy

This project builds the Game Boy music compilation ROM from the tracked
source-of-truth song projects in `music/`.

## Requirements

- RGBDS: `rgbasm`, `rgblink`, and `rgbfix`
- `xm2gb`
- Ruby
- Python 3 for `make verify`; verifier dependencies are installed into
  `build/venv`

## Common Commands

Run these from `music/mixcart/`:

```sh
make
make size-report
make duration-report
make verify
make verify-diff
make gbs
make verify-gbs
make clean
```

`make` writes the ROM to `build/Mixcart.gb`.

`make verify` runs the headless playback checks. It also builds fixture ROMs
under `build/` for paging and short-duration auto-advance coverage.

`make verify-diff` is slower. It builds temporary standalone ROMs from tracked
source files and compares their audio behavior against the matching compilation
songs.

## Build a custom cartridge

For a recording, keep your running order in a text file outside the repo.
Use one project name per line from the `SONGS` list in [songs.mk](songs.mk).
For example, save the following in `$HOME/songs.txt`.

```text
live-and-learn
welcome-to-paradise
ribbon
```

From `music/mixcart/`, run these commands to build the ROM, check the
timings and test playback for this selection.

```sh
make PLAYLIST="$HOME/songs.txt"
make PLAYLIST="$HOME/songs.txt" duration-report
make PLAYLIST="$HOME/songs.txt" verify
```

Album and Singles follow the file order. Shuffle draws from the same songs.
Blank lines are ignored. Empty lists, duplicate entries and unknown names
fail the build. Only the selected projects need to be present. Each keeps
its assigned bank, so a shorter playlist can still produce a full-size ROM.

For a quick build, pass the list directly instead of using a file.

```sh
make SONGS='live-and-learn welcome-to-paradise ribbon'
```

Both methods write `build/Mixcart.gb`. Copy it elsewhere to keep an edition.
Repeat the same option with `size-report` or `verify-diff`. Running plain
`make` restores the full cartridge. No clean step or edits to `songs.mk`
are needed. To run the playlist build tests, use
`python3 -B tools/test_playlists.py`.

## Build a multi-track GBS

Run `make gbs` to create `build/Mixcart.gbs` with all 25 tracks in the
order listed in [songs.mk](songs.mk). A GBS player selects tracks and
controls how long they loop. The cartridge's menu, automatic transitions
and duration settings are separate.

For a shorter GBS, use the project names in the desired order.

```sh
make gbs GBS_SONGS='ice-cap-zone live-and-learn risa-furanku-420' GBS_TITLE='My Mixcart'
```

The list must contain 1–31 distinct names from the manifest. The builder
assigns one consecutive bank per song. The limit keeps bank numbers within
the five bits supported by Game Music Emu. The `GBS_SONGS` setting affects
only the GBS. Even `make all gbs GBS_SONGS=ice-cap-zone` builds the full
cartridge. To restore the full sound file, run `make gbs` again.
[Metadata settings](../../lib/gb/README.md#gbs-builds) also apply here.
GBS v1 has one title for the file. The tracks are selected by number.

Run `make verify-gbs` with the same settings to build and check the file.
It requires Python 3 and the Game Music Emu shared library (set `LIBGME`
to its path if needed). It compares each song bank against a fresh standalone
build, checks six minutes of stereo playback per track and tests restarting.
For playlist and build failure tests without the player library, run
`python3 -B tools/test_album.py`.

## Controls

The root menu chooses `ALBUM`, `SHUFFLE`, or `SINGLES`. `SINGLES` opens the
paged manual song list. Cursor movement in the root menu, song list, and pause
menu plays the D-Pad Hero menu-change sound effect. A and START confirmation,
and B cancel/back actions, do not play a sound effect.

## Adding A Song

1. Make sure the standalone source project is tracked by git and builds on its
   own.
2. Make sure the source `main.s` contains the correct `SNOWBRO NNN` header
   string.
3. Add the slug to `SONGS` in `songs.mk`, in `SNOWBRO NNN` chronological order.
   This order is used by both `ALBUM` and the `SINGLES` menu.
4. Add the song fields in `songs.mk`:
   - `<slug>_SOURCE`
   - `<slug>_XM`
   - `<slug>_INSTRUMENTS`
   - `<slug>_SONG_ASM`
   - `<slug>_MAIN_ASM`
   - `<slug>_PREFIX`
   - `<slug>_BANK`
   - `<slug>_TITLE`
5. Add `<slug>_SOURCE_ASSEMBLER := wla-gb` only for explicitly supported
   WLA-GB projects. RGBASM is the default.
6. Use the generic visualizer by default. Add visualizer hook fields only when
   the song has a custom visualizer ready.
7. Run `make duration-report` and copy the suggested
   `<slug>_DURATION_SECONDS` value into `songs.mk`, unless a documented
   listening pass shows the song needs a small musical-transition exception.
8. Run `make size-report`, `make verify`, and `make verify-diff`.
9. Listen to the ROM in an emulator or on hardware before treating the song as
   convention-ready.

## Refreshing Durations

When a source XM, instrument map, or song assembly file changes, run:

```sh
make duration-report
```

The report analyzes the generated song data that the compilation assembles. It
simulates order flow, row timing, and speed commands, including songs that
change speed during playback.

By default, the Makefile applies `DURATION_MARGIN_SECONDS ?= -1`, so suggested
durations advance about one second before the detected loop point. Override it
only when intentionally recalibrating:

```sh
make duration-report DURATION_MARGIN_SECONDS=0
```

After updating any `*_DURATION_SECONDS` values, run:

```sh
make verify
```

Manual listening is useful for checking whether the transition feels right, but
stopwatch timing should not be the source of truth. If a song is designed as a
seamless loop and the default margin cuts the phrase short, keep a documented
per-song override in `songs.mk`.
