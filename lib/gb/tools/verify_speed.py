"""Run simultaneous music and SFX tempo commands in the three RGBDS players."""

import re
import struct
import subprocess
import tempfile
from pathlib import Path

from pyboy import PyBoy

ROOT = Path(__file__).resolve().parents[3]
SHARED = """
DEF SOUND_ENGINE_ENABLE_SFX EQU 1
INCLUDE "sound-engine.s"

SECTION "Dispatch", ROM0[$28]
    add a
    pop hl
    ld e, a
    ld d, 0
    add hl, de
    ld e, [hl]
    inc hl
    ld d, [hl]
    push de
    ret

SECTION "Header", ROM0[$100]
    ds $50
SECTION "Effects", ROM0
SFXInstrumentTable::
SFXPatternTable::
    dw SpeedEffect
"""
PROBE = """
SECTION "Speed test", ROM0
SpeedTest:
    di
    ld sp, $fffe
    ld a, $80
    ldh [rNR52], a
    ld hl, .song
    call StartSong
if NUM_TRACKS == 8
    xor a
    call PlayTrack3SFX
endc
    ld b, 24
.tick:
    push bc
    call UpdateSound
.sample:
    pop bc
    dec b
    jr nz, .tick
    jr @
.song:
    db $ff,0,5,$ff,3,5
    dw 0, .patterns
    db 0,$fe,0, 1,$fe,3
.patterns:
    dw .steady, .changes
.steady:
    db 4,0
.changes:
    db 4,$0e, $cf,$f3, $f2,17,$f3, $c5,$f3
SpeedEffect:
    db 3,$07, $c1,$f3, $f2,9,$f3, $c3,$f3
"""


def verify(project, temp):
    source = SHARED if project == "lib/gb" else 'INCLUDE "main.s"\n'
    (temp / "test.s").write_text("DEF NO_SONG_SPEED_ADJUSTMENT EQU 1\n" + source + PROBE)
    subprocess.run(["rgbasm", "-o", temp / "test.o", temp / "test.s"], cwd=ROOT / project, check=True)
    subprocess.run(["rgblink", "-t", "-n", "test.sym", "-o", "test.gb", "test.o"], cwd=temp, check=True)
    rom = temp / "test.gb"
    symbols = {name: int(addr, 16) for addr, name in re.findall(
        r"^00:([0-9a-fA-F]{4})\s+(\S+)", (temp / "test.sym").read_text(), re.M)}
    # Redirect the scratch ROM's entry point and first effect to our fixture.
    data = bytearray(rom.read_bytes())
    struct.pack_into("<BH", data, 0x100, 0xc3, symbols["SpeedTest"])
    has_sfx = project != "games/duel"
    if has_sfx:
        struct.pack_into("<H", data, symbols["SFXPatternTable"], symbols["SpeedEffect"])
    rom.write_bytes(data)
    subprocess.run(["rgbfix", "-v", "-p", "0xff", rom], check=True)
    gb = PyBoy(str(rom), window="null", sound_emulated=True, log_level="ERROR")
    speeds = []
    tracks = symbols["wTracks"]
    count = 8 if has_sfx else 4

    def sample(_):
        speeds.append(list(gb.memory[tracks:tracks + 26 * count:26]))

    try:
        gb.set_emulation_speed(0)
        hook = symbols["SpeedTest.sample"]
        gb.hook_register(hook // 0x4000, hook, sample, None)
        gb.tick(120, False, False)
    finally:
        gb.stop(save=False)

    music = [5] * 5 + [16] * 16 + [17] * 3
    effect = [2] * 2 + [9] * 9 + [4] * 4 + [0xff] * 9
    if len(speeds) != len(music):
        raise RuntimeError(f"{project}: expected {len(music)} ticks, got {len(speeds)}")
    for tick, speed in enumerate(music):
        expected = [0xff, speed, 0xff, speed]
        if has_sfx:
            expected.extend([0xff, 0xff, 0xff, effect[tick]])
        if speeds[tick] != expected:
            raise RuntimeError(f"{project} tick {tick}: expected {expected}, got {speeds[tick]}")
    print(f"{project}: track speeds passed")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        for player in ("lib/gb", "games/duel", "games/d-pad-hero"):
            verify(player, Path(tmp))
