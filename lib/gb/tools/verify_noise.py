"""Exercise the shared CH4 renderer on every possible lookup index."""

import subprocess
import tempfile
from pathlib import Path

from pyboy import PyBoy


LIB = Path(__file__).resolve().parents[1]
FIXTURE = """
INCLUDE "sound-engine.s"

SECTION "Entry", ROM0[$100]
    nop
    jp Test
SECTION "Test", ROM0[$150]
Test:
    di
    ld sp, $fffe
    ld a, $80
    ldh [rNR52], a
    ld hl, SilentSong
    call StartSong
    ; Select long LFSR mode and seed NR43 with a nonzero register value
    ; so omitting the first render cannot produce a false pass.
    xor a
    ld [wTracks + 3 * Track_SIZEOF + Track_Square_DutyCtrl], a
    ld a, $77
    ldh [rNR43], a
    ; First exercise the exact idle period installed by StartSong.
    call RenderChannel4
    ldh a, [rNR43]
    ld [$c100], a
    ; Sweep all 256 values of (period >> 5) & $ff, including the
    ; upper bits that must never leak into the table index.
    ld bc, 0
    ld de, $c200
.loop:
    push bc
    push de
    ld hl, wTracks + 3 * Track_SIZEOF + Track_PeriodLo
    ld a, c
    ld [hli], a
    ld [hl], b
    call RenderChannel4
    pop de
    pop bc
    ldh a, [rNR43]
    ld [de], a
    ld hl, 32
    add hl, bc
    ld b, h
    ld c, l
    inc e
    jr nz, .loop
    ld a, $aa
    ld [$c101], a
    jr @
SilentSong:
    db $ff, $ff, $ff, $ff
    dw 0, 0
"""


def main():
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        (root / "test.s").write_text(FIXTURE)
        subprocess.run(["rgbasm", "-I", LIB, "-I", LIB.parent.parent / "music/super-mario-land",
                        "-o", "test.o", "test.s"], cwd=root, check=True)
        subprocess.run(["rgblink", "-n", "test.sym", "-o", "test.gb", "test.o"], cwd=root, check=True)
        subprocess.run(["rgbfix", "-v", "test.gb"], cwd=root, check=True)
        table = next(int(line[3:7], 16) for line in (root / "test.sym").read_text().splitlines()
                     if line.endswith(" NR43Values"))
        rom = root / "test.gb"
        expected = rom.read_bytes()[table:table + 64]
        gb = PyBoy(str(rom), window="null", sound_emulated=True)
        try:
            gb.set_emulation_speed(0)
            gb.tick(100, False, False)
            if gb.memory[0xc101] != 0xaa:
                raise RuntimeError("noise test ROM did not finish")
            if gb.memory[0xc100] != expected[63]:
                raise RuntimeError("incorrect NR43 at startup")
            for index, value in enumerate(gb.memory[0xc200:0xc300]):
                if value != expected[index % 64]:
                    raise RuntimeError(f"incorrect NR43 at period {index * 32:#06x}")
        finally:
            gb.stop(save=False)
    print("CH4 startup and all 256 noise indices passed")


if __name__ == "__main__":
    main()
