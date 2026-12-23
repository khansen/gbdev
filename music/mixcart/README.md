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
make verify-durations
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
GBS v1 has a single title and artist field for the entire file. Multi-track
builds credit `Various Artists / arr. K.Hansen`. A one-track selection uses
that song's standalone artist credit. Tracks are selected by number.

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
   own. List the original artists in [credits.json](../../lib/gb/credits.json)
   under the song's directory name. Use `credits` for full names and `artist`
   if the GBS needs a shorter byline.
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
7. Run `make duration-report` and `make verify-durations` to check the loop points.
8. Run `make size-report`, `make verify`, and `make verify-diff`.
9. Listen to the ROM in an emulator or on hardware before treating the song as
   convention-ready.

## Song timing

Singles loops the complete arrangement. Album and Shuffle normally play
one pass, shortening only the long quiet endings checked in `songs.mk`.
The 22 measured endings retain 37 ticks after the last active channel,
allowing up to seven ticks for the output to settle and another 30
(about half a second) of quiet. Dire, Dire Docks, Ice Cap Zone and Risa
Furanku 420 retain their full endings. No opening notes or rests change.

```sh
make AUTO_GAP_FRAMES=30
make TRIM_QUIET_TAILS=0
make TRIM_QUIET_TAILS=0 AUTO_GAP_FRAMES=60
```

`AUTO_GAP_FRAMES` adds 0 to 255 frames (unpadded decimal, default 0)
after each automatic change, including wraparound. It adds to any quiet
time in the music and screen setup. Volume and mutes remain responsive.
Pause freezes the gap. Manual starts, restarts and skips play immediately.
`TRIM_QUIET_TAILS=0` restores every full pass. Both options also work with
a custom playlist. Neither setting changes GBS or standalone playback.

The build derives the first loop point from the converted patterns and
speed changes. Each optional `_QUIET_TAIL` line gives the verified pass
length and number of quiet ticks at its end. If the length changes the
build stops. Recheck the audio and channel levels after arrangement or
instrument edits, even when the duration stays the same. Remove the pair
to keep the full ending until it has been checked again.

`make duration-report` shows the full and automatic lengths of each song in sound
engine ticks, the first loop point on each channel and approximate seconds
at the Game Boy refresh rate (about 59.73 Hz). Totals exclude pauses and
screen changes. All active channels must agree on a loop point between
1 and 65,535 ticks. Songs that change speed must use all four channels
because the engine writes the new speed to every channel.

If you press Start on the last tick, Resume advances to the next song.

`make verify-durations` plays the entire Album through wraparound in PyBoy.
It counts calls to the sound engine and checks that no song restarts early.
A second run restores the skipped tail in emulator memory and checks
that every active channel enters its loop exactly one tick after the full
pass. It also checks the measured trailing channel levels. Both runs count
the gap frames separately and require silent routing throughout each wait.
Use the same `SONGS` or `PLAYLIST` option as for the build to test a subset.

A separate 30-frame fixture in `make verify` checks gap controls, manual
changes and pause in Album and Shuffle. The short auto-advance fixture uses
`SONG_DURATION_TICKS_OVERRIDE=61` to exercise transitions quickly. Omit
this test override for listening and for `make verify-durations`.
