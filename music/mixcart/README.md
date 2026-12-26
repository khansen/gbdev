# Mixcart for Game Boy

Mixcart builds a Game Boy music cartridge from the standalone projects
in [music/](../).

## Requirements

- RGBDS: `rgbasm`, `rgblink`, and `rgbfix`
- [xm2gb 7](https://github.com/khansen/xm2nes/releases/tag/v7.0.0)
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
The title screen shows a fixed edition date. To use today's date, run
`make EDITION_DATE="$(date +%F)"`.

`make verify` runs the headless playback checks. It also builds fixture ROMs
under `build/` for paging and short-duration auto-advance coverage.

`make verify-diff` is slower. It builds temporary standalone ROMs from tracked
source files and compares their audio behavior against the matching compilation
songs.

## Build a custom cartridge

For a recording, keep your running order in a text file outside the repo.
Use one project name per line from `SONGS` or `EXTRA_SONGS` in [songs.mk](songs.mk).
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
fail the build. Only the selected projects need to be present. The linker
packs them into shared ROM banks, so shorter playlists can produce smaller ROMs.

For a quick build, pass the list directly instead of using a file.

```sh
make SONGS='maple-leaf-rag house-of-the-rising-sun'
```

Both methods write `build/Mixcart.gb`. Copy it elsewhere to keep an edition.
Repeat the same option with `size-report` or `verify-diff`. Running plain
`make` restores the default cartridge. No clean step or edits to `songs.mk`
are needed. To run the playlist build tests, use
`python3 -B tools/test_playlists.py`.

## Build a multi-track GBS

Run `make gbs` to create `build/Mixcart.gbs` with the default tracks in the
order listed in [songs.mk](songs.mk). The GBS player controls track
selection and looping.

For a shorter GBS, use the project names in the desired order.

```sh
make gbs GBS_SONGS='ice-cap-zone live-and-learn risa-furanku-420' GBS_TITLE='My Mixcart'
```

Use 1–31 distinct names from [songs.mk](songs.mk). The limit keeps the
GBS compatible with Game Music Emu. `GBS_SONGS` affects only the GBS.
Run `make gbs` again to restore the default track list.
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
3. In `songs.mk`, add the slug to `SONGS` in release order for the default
   edition, or to `EXTRA_SONGS` for custom playlists only.
4. Add the song fields in `songs.mk`:
   - `<slug>_SOURCE`
   - `<slug>_XM`
   - `<slug>_INSTRUMENTS`
   - `<slug>_SONG_ASM`
   - `<slug>_MAIN_ASM`
   - `<slug>_PREFIX`
   - `<slug>_TITLE` (up to 16 characters)
5. Add `<slug>_SOURCE_ASSEMBLER := wla-gb` only for explicitly supported
   WLA-GB projects. RGBASM is the default. For D-Pad Hero arrangements,
   follow the [XM speed settings](../../lib/gb/README.md#compile-time-options).
6. Use the generic visualizer by default. Add visualizer hook fields only when
   the song has a custom visualizer ready.
7. Check the ROM and GBS with a playlist that includes the new song.
   For example, to test both D-Pad Hero arrangements, run

   ```sh
   songs='maple-leaf-rag house-of-the-rising-sun'
   make SONGS="$songs" size-report duration-report verify verify-durations verify-diff
   make GBS_SONGS="$songs" verify-gbs
   ```

8. Listen to the ROM in an emulator or on hardware.

## Song timing

Singles loops the complete arrangement. Album and Shuffle shorten long
quiet endings marked in [songs.mk](songs.mk), leaving about half a second
of silence after the fade. All other songs play a full pass.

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

`make verify-durations` checks the full Album, loop points and gaps in
PyBoy. Use the same `SONGS` or `PLAYLIST` option as for the build.
