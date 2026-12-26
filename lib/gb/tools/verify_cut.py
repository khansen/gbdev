"""Drive real held-note commands through the Game Boy sequencer in PyBoy."""

import subprocess
import tempfile
from pathlib import Path

from pyboy import PyBoy

LIB = Path(__file__).resolve().parents[1]
FIXTURE = """
DEF NO_SONG_SPEED_ADJUSTMENT EQU 1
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

SECTION "Entry", ROM0[$100]
    nop
    jp Test
SECTION "Test", ROM0[$150]
Test:
    di
    ld sp, $fffe
    ld a, $80
    ldh [rNR52], a
    ld hl, Song
    call StartSong
    ld de, $c200
    ld b, 13 * 5
.tick:
    push bc
    push de
    call UpdateSound
    pop de
    ld hl, wTracks + Track_Effect_Pos
    ld bc, Track_SIZEOF
    rept 4
        ld a, [hl]
        ld [de], a
        inc de
        push hl
        inc l
        inc l
        inc l
        assert Track_MasterVol == Track_Effect_Pos + 3
        ld a, [hl]
        ld [de], a
        inc de
        inc l
        inc l
        assert Track_PeriodLo == Track_MasterVol + 2
        ld a, [hli]
        ld [de], a
        inc de
        ld a, [hl]
        ld [de], a
        inc de
        pop hl
        add hl, bc
    endr
    pop bc
    dec b
    jr nz, .tick
    ld a, $aa
    ld [$c100], a
    jr @
Song:
    db 0,5, 0,5, 0,5, 0,5
    dw Instruments, Patterns
    db 0, $fe, 0
Instruments:
    dw Sustain
    db 0,0,0,$80,0,0
Sustain:
    db $f0, 0,$f0,$ff, $18,0,0, $ff,$ff
Patterns:
    dw Pattern
Pattern:
    db 13, $ff
    db $f2,5, $b0, $e5,$37, $24
    db $e4,$73, $f3
    db $e5,$38, $f3
    db $e5,$49, $f3
    db $e5,$38, $24
    db $e3,4, $18
    db $e8,4, $f3       ; held cut after portamento
    db $df, $e8,4, $f3  ; repeated held cut, restore volume without a note
    db $1f
    db $df, $e8,0, $f3  ; immediate cut
    db $e4,$73, $24
    db $e4,$73, $f3     ; vibrato continues
    db $e8,4, $24       ; cut on a new note
    db $df, $e4,$70, $24 ; zero depth
"""


def main():
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        (root / "test.s").write_text(FIXTURE)
        subprocess.run(["rgbasm", "-I", LIB, "-o", "test.o", "test.s"], cwd=root, check=True)
        subprocess.run(["rgblink", "-o", "test.gb", "test.o"], cwd=root, check=True)
        subprocess.run(["rgbfix", "-v", "test.gb"], cwd=root, check=True)
        gb = PyBoy(str(root / "test.gb"), window="null", sound_emulated=True)
        try:
            gb.set_emulation_speed(0)
            gb.tick(120, False, False)
            if gb.memory[0xc100] != 0xaa:
                raise RuntimeError("cut test ROM did not finish")
            # Each position is sampled after the effect has run for that tick.
            cuts = {6: 4, 7: 4, 8: 0, 11: 4}
            phases = {row: range(1, 6) for row in cuts}
            phases[3] = [5, 0, 1, 2, 3]  # Arpeggio wraps every six ticks.
            phases[10] = [42, 49, 56, 63, 70]  # Vibrato advances by seven.
            phases[12] = [7, 14, 21, 28, 35]
            for row, phase in phases.items():
                for tick, pos in enumerate(phase):
                    expected = [pos, 0 if tick >= cuts.get(row, 5) else 0xf0]
                    for track in range(4):
                        addr = 0xc200 + 16 * (row * 5 + tick) + 4 * track
                        actual = list(gb.memory[addr:addr + 2])
                        if actual != expected:
                            raise RuntimeError(f"track {track} row {row} tick {tick}: "
                                               f"expected phase/volume {expected}, got {actual}")

            def periods(track, row):
                start = 0xc200 + 16 * row * 5 + 4 * track + 2
                return [bytes(gb.memory[i:i + 2]) for i in range(start, start + 80, 16)]

            for track in range(4):
                normal = periods(track, 9)
                if len(set(normal)) < 2 or periods(track, 12) != [normal[0]] * 5:
                    raise RuntimeError(f"track {track}: wrong vibrato depth")
        finally:
            gb.stop(save=False)
    print("Held and new-note cuts and continuous vibrato/arpeggio passed on all four tracks")


if __name__ == "__main__":
    main()
