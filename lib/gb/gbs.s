; GBS v1. The player calls Init with the zero-based song in A, and Play
; once per VBlank. There is no cartridge UI, interrupt handler or timer.
DEF NO_SONG_SPEED_ADJUSTMENT EQU 1
INCLUDE "sound-engine.s"

SECTION "GBS", ROM0[0]
    ; Private link information before the header for removing bank padding.
    dw SongsEnd
    ds $400 - $70 - 2
    db "GBS", 1, (PlaylistEnd - Playlist) / 5, 1
    dw LoadAddress, Init, Play, $fffe
    db 0, 0
    INCBIN "metadata.bin"
LoadAddress:
    assert @ == $400
    ds $28
    ; The engine's RST $28 dispatches relative to the GBS load address.
    add a
    pop hl
    ld e, a
    ld d, 0
    add hl, de
    ld e, [hl]
    inc hl
    ld d, [hl]
    push de
    pop hl
    jp hl

Init:
    ; A player can switch subsongs without clearing RAM or the APU.
    push af
    xor a
    ldh [rNR52], a
    ld hl, STARTOF("Sound WRAM")
    ld b, SIZEOF("Sound WRAM")
    call Clear
    ld hl, STARTOF("Sound HRAM")
    ld b, SIZEOF("Sound HRAM")
    call Clear
    ld a, $80
    ldh [rNR52], a
    ld a, $77
    ldh [rNR50], a
    ; Match the standalone pre-song render of the zeroed CH4 period.
    ; This keeps the first NR43 change deterministic even on a restart.
    ld a, [NR43Values]
    ldh [rNR43], a

    pop af
    ld l, a
    ld h, 0
    ld d, h
    ld e, l
    add hl, hl
    add hl, hl
    add hl, de
    ld de, Playlist
    add hl, de
    ld a, [hli]
    ld [$2000], a
    ld a, [hli]
    ld e, a
    ld a, [hli]
    ld d, a
    ld a, [hli]
    ld h, [hl]
    ld l, a

    xor a
    ldh [rNR30], a
    ld c, $30
.wave:
    ld a, [hli]
    ldh [c], a
    inc c
    bit 6, c
    jr z, .wave
    ld a, $80
    ldh [rNR30], a
    ld h, d
    ld l, e
    jp StartSong

Clear:
    ld [hli], a
    dec b
    jr nz, Clear
    ret

Play:
    jp UpdateSound

Playlist:
    INCLUDE "playlist.inc"
PlaylistEnd:
    INCLUDE "songs.inc"
SongsEnd:
