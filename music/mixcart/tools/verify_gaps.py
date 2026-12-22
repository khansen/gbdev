#!/usr/bin/env python3
"""Exercise automatic waits and controls on an actual Mixcart ROM."""

import sys
from pathlib import Path

from verify_playback import (
    MAIN_STATE_PLAY, NR51, TRACK_SIZEOF, catalog_durations,
    make_pyboy, parse_sym, read_word, require, stop_pyboy,
)


def exercise(rom, gap, shuffle, action):
    sym = parse_sym(rom.with_suffix(".sym"))
    gb = make_pyboy(rom)
    ram = gb.memory
    starts = []
    ticks = []
    waits = []
    paused = []
    active = []
    controls = []
    effects = []

    def start(_):
        starts.append(ram[sym["hCurrentSong"]])

    def update(_):
        if starts and ram[sym["hMainState"]] == MAIN_STATE_PLAY:
            ticks.append(len(starts))
            if len(starts) == 2:
                # Sample before a first-row command (Risa sets volume to zero).
                controls.append((ram[sym["hMasterVol"]], ram[sym["hSoundStatus"]] & 15))

    def play(_):
        counter = sym["hAutoAdvanceFrames"]
        if len(starts) == 1 and ticks == [1]:
            # Trigger an automatic change without waiting a whole song.
            ram[counter], ram[counter + 1] = 1, 0
        if len(starts) != 2:
            return
        if ticks[-1] == 2:
            active.append((ram[NR51], ram[sym["wTracks"] + 4 * TRACK_SIZEOF]))
            return
        track = sym["wTracks"]
        waits.append((ram[NR51], read_word(gb, counter), bytes(ram[track:track + 4 * TRACK_SIZEOF])))
        if action is not None and len(waits) == 1:
            ram[sym["hButtonsPressed"]] = 0x42  # B and Up
        if action is not None and len(waits) == 3:
            ram[sym["hButtonsPressed"]] = 8  # Start

    def pause(_):
        paused.append(ram[sym["hAutoGap"]])
        if action == 0:
            # Move the cursor for real, then cancel before the blip finishes.
            if len(paused) == 3:
                ram[sym["hButtonsPressed"]] = 0x80  # Down
            effects.append(ram[sym["wTracks"] + 4 * TRACK_SIZEOF])
        if len(paused) == 6:
            # Navigate to Restart or Next, or cancel the menu with B.
            if action:
                ram[sym["hCurrentPauseMenuItem"]] = action
            ram[sym["hButtonsPressed"]] = 1 if action else 2

    try:
        gb.set_emulation_speed(0)
        gb.tick(160, False, False)
        lengths = catalog_durations(gb, sym)
        if shuffle:
            gb.button("down")
            gb.tick(12, False, False)
        for name, hook in (("StartSong", start), ("UpdateSound", update),
                           ("MainFunc_Play", play), ("MainFunc_Pause", pause)):
            gb.hook_register(0, sym[name], hook, None)
        gb.button("a")
        for _ in range(gap + 40):
            gb.tick(1, False, False)
            if active or (action and len(ticks) >= 2):
                break
        require(len(starts) >= 2 and ticks[:1] == [1], "no automatic transition")
        require(ram[sym["hPlaybackMode"]] == int(shuffle), "incorrect playback mode")
        require(all(route == 0 and timer == lengths[starts[1]] and state == waits[0][2]
                    for route, timer, state in waits), "gap changed tracks, routing or duration")
        if action is not None:
            require(paused == [gap - 3] * 6, f"pause failed to freeze gap: {paused}")
        if action:
            require(len(waits) == 3 and ticks[:2] == [1, 3], "manual song change kept gap")
        else:
            require(len(waits) == gap and ticks[:2] == [1, 2], f"gap length {len(waits)}, expected {gap}")
            if action == 0:
                require(effects[-1] != 0xff, "test failed to start a menu sound")
                require(active and active[0][1] == 0xff,
                        "menu SFX displaced pulse 1 on the first music tick")
            volume, mask = (0xe0, 1) if action is not None else (0xf0, 0)
            require(active and active[0][0], "missing output routing at first tick")
            require(controls[0] == (volume, mask), f"wrong volume or mute before first tick: {controls}")
    finally:
        stop_pyboy(gb)


if __name__ == "__main__":
    frames = int(sys.argv[2])
    for shuffle in (False, True):
        for action in ([None, 0, 1, 3] if frames >= 3 else [None]):
            exercise(Path(sys.argv[1]), frames, shuffle, action)
    print(f"ok Album and Shuffle transitions with {frames} extra frames")
