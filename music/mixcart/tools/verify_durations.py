#!/usr/bin/env python3
"""Check the cartridge countdown against actual engine calls and order jumps."""

from __future__ import annotations

import sys
from pathlib import Path

from verify_playback import (
    MAIN_STATE_PAUSE, MAIN_STATE_PLAY, PLAYBACK_MODE_ALBUM, PLAYBACK_MODE_SHUFFLE,
    TRACK_ORDER_POS, TRACK_SIZEOF,
    VerifyFailure, catalog_durations, make_pyboy, music_speeds, parse_sym,
    read_word, require, stop_pyboy,
)


def run_album(rom: Path, probe: bool) -> None:
    symbols = parse_sym(rom.with_suffix(".sym"))
    gb = make_pyboy(rom)
    ram = gb.memory
    index = -1
    calls = 0
    channels = set()
    jumps = {}

    def start(_):
        nonlocal index, calls
        if index == len(lengths):
            return
        if index >= 0:
            expected = lengths[index] + int(probe)
            require(calls == expected, f"song {index}: {calls} updates, expected {expected}")
            wanted = dict.fromkeys(channels, expected) if probe else {}
            require(jumps == wanted, f"song {index}: loop ticks {jumps}, expected {wanted}")
        index += 1
        require(ram[symbols["hCurrentSong"]] == index % len(lengths), "wrong Album order")
        calls = 0
        jumps.clear()

    def update(_):
        nonlocal calls, channels
        if not 0 <= index < len(lengths):
            return
        require(ram[symbols["hMainState"]] == MAIN_STATE_PLAY,
                f"song {index}: unexpected sound update during handoff")
        calls += 1
        if calls == 1:
            speeds = music_speeds(gb, symbols["wTracks"])
            channels = {n for n, speed in enumerate(speeds) if speed != 0xff}
            require(bool(channels), f"song {index}: no active channels")
        # Let the engine execute the first tick of pass two in a separate
        # run. Holding the last tick also works for a 65535-tick song.
        if probe and calls == lengths[index]:
            addr = symbols["hAutoAdvanceFrames"]
            require(read_word(gb, addr) == 1, f"song {index}: incorrect final countdown")
            ram[addr] = 2

    def order_jump(_):
        if not 0 <= index < len(lengths):
            return
        channel = gb.register_file.B
        # DE points to the target byte. The engine has already incremented
        # the current order position past the jump opcode.
        pos = ram[symbols["wTracks"] + TRACK_SIZEOF * channel + TRACK_ORDER_POS]
        target = ram[(gb.register_file.D << 8) | gb.register_file.E]
        if target <= ((pos - 1) & 0xff):
            jumps.setdefault(channel, calls)

    # PyBoy can swallow exceptions raised inside hooks. Re-raise the first
    # failure outside the emulator before accepting any results.
    failures = []

    def guarded(hook):
        def callback(context):
            if not failures:
                try:
                    hook(context)
                except Exception as exc:
                    failures.append(exc)
        return callback

    try:
        gb.set_emulation_speed(0)
        gb.tick(160, False, False)
        lengths = catalog_durations(gb, symbols)
        require(lengths and all(lengths), "empty catalog or zero duration")
        for name, hook in (("StartSong", start), ("UpdateSound", update),
                           ("UpdateSound.order_special", order_jump)):
            gb.hook_register(0, symbols[name], guarded(hook), None)
        gb.button("a")
        # Allow screen redraws and a little slack, but fail on a stalled song.
        for _ in range(1 + (sum(lengths) + len(lengths) * 16) // 512):
            gb.tick(512, False, False)
            if failures:
                raise failures[0]
            if index == len(lengths):
                break
        require(index == len(lengths), f"Album stalled at song {index}, tick {calls}")
        label = "first tick of pass two" if probe else "unmodified Album and wrap"
        print(f"ok {label}, {len(lengths)} songs, {sum(lengths)} first-pass ticks")
    finally:
        stop_pyboy(gb)


def pause_at_end(rom: Path, shuffle: bool) -> None:
    # Inject a single Start edge after polling on the last music update.
    # A host PyBoy frame can end in the middle of the VBlank handler.
    symbols = parse_sym(rom.with_suffix(".sym"))
    gb = make_pyboy(rom)
    ram = gb.memory
    starts = []
    calls = []

    def start(_):
        starts.append(ram[symbols["hCurrentSong"]])

    def press_start(_):
        if len(starts) == 1:
            calls.append(read_word(gb, symbols["hAutoAdvanceFrames"]))
            if calls[-1] == 1:
                ram[symbols["hButtonsPressed"]] = 0x08

    try:
        gb.set_emulation_speed(0)
        gb.tick(160, False, False)
        lengths = catalog_durations(gb, symbols)
        if shuffle:
            gb.button("down")
            gb.tick(15, False, False)
        gb.hook_register(0, symbols["StartSong"], start, None)
        gb.hook_register(0, symbols["MainFunc_Play"], press_start, None)
        gb.button("a")
        gb.tick(8, False, False)
        require(len(starts) == 1, "expected one song start")
        mode = PLAYBACK_MODE_SHUFFLE if shuffle else PLAYBACK_MODE_ALBUM
        require(ram[symbols["hPlaybackMode"]] == mode, "wrong playback mode")
        first = starts[0]
        duration = lengths[first]
        gb.tick(duration, False, False)
        require(ram[symbols["hMainState"]] == MAIN_STATE_PAUSE, "Start lost at song end")
        require(read_word(gb, symbols["hAutoAdvanceFrames"]) == 0, "final tick uncounted")
        if shuffle:
            expected = ram[symbols["wShuffleBag"] + (1 % len(lengths))]
        else:
            expected = 1 % len(lengths)
        gb.button("b")
        for _ in range(20):
            if len(starts) >= 2:
                break
            gb.tick(1, False, False)
        require(starts[:2] == [first, expected], f"wrong song after resume: {starts}")
        require(calls == list(range(duration, 0, -1)), "unexpected tick around pause")
        print("ok final-tick pause and resume in", "Shuffle" if shuffle else "Album")
    finally:
        stop_pyboy(gb)


if __name__ == "__main__":
    try:
        for probe in (False, True):
            run_album(Path(sys.argv[1]), probe)
        for shuffle in (False, True):
            pause_at_end(Path(sys.argv[1]), shuffle)
    except VerifyFailure as exc:
        sys.exit(f"error: {exc}")
