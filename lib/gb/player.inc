; Standalone four-channel player. The project supplies Song, DefaultWavRam
; and a zero-terminated list of centered title and credit lines.
INCLUDE "hardware.inc"
INCLUDE "sound-engine.inc"
INCLUDE "ui/font.inc"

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
    pop hl
    jp hl

SECTION "VBlank", ROM0[$40]
    reti

SECTION "Entry", ROM0[$100]
    nop
    jp Boot
    ds $134-@, 0

SECTION "Cartridge", ROM0[$144]
    ds $150-@, 0

SECTION "Controller", HRAM
hLastPad: db

SECTION "Player", ROM0
Boot:
    di
    ld sp, $fffe
    ld b, a
    ldh a, [rLCDC]
    bit 7, a
    jr z, .lcdOff
.wait:
    ldh a, [rLY]
    cp 144
    jr c, .wait
.lcdOff:
    xor a
    ldh [rLCDC], a
    ldh [rSCX], a
    ldh [rSCY], a
    ldh [rNR52], a
    ld a, b
    cp $11
    jr nz, .dmg
    ld a, $80
    ldh [rBCPS], a
    ld hl, Palette
    ld b, PaletteEnd - Palette
.color:
    ld a, [hli]
    ldh [rBCPD], a
    dec b
    jr nz, .color
    ld a, 1
    ldh [rVBK], a
    call ClearMap
    ld hl, $9800 + 2 * 32
    ld b, 3 * 32
    ld a, 1
.highlight:
    ld [hli], a
    dec b
    jr nz, .highlight
    xor a
    ldh [rVBK], a
.dmg:
    ld a, $e4
    ldh [rBGP], a
    call ClearMap
    ld hl, Tiles
    ld de, $8000
    ld bc, TilesEnd - Tiles
    call Copy
    ld hl, Credits
    call WriteLines
    ld hl, Labels
    call WriteLines

    xor a
    ld hl, STARTOF("Sound HRAM")
    ld b, SIZEOF("Sound HRAM")
    call Clear
    ld hl, STARTOF("Sound WRAM")
    ld b, SIZEOF("Sound WRAM")
    call Clear
    ldh [hLastPad], a
    ld a, $80
    ldh [rNR52], a
    ld a, $77
    ldh [rNR50], a
    ld hl, DefaultWavRam
    ld de, _AUD3WAVERAM
    ld bc, 16
    call Copy
    ld a, $80
    ldh [rNR30], a
    ld hl, Song
    call StartSong

    xor a
    ldh [rIF], a
    ld a, IEF_VBLANK
    ldh [rIE], a
    ld a, LCDCF_ON | LCDCF_BGON | LCDCF_BG8000
    ldh [rLCDC], a
    ei
.frame:
    halt
    nop
    call PollPad
    call DrawMeters
    call UpdateSound
    jr .frame

ClearMap:
    ld hl, $9800
    ld c, 4
    xor a
.page:
    ld b, 0
    call Clear
    dec c
    jr nz, .page
    ret

Clear:
    ld [hli], a
    dec b
    jr nz, Clear
    ret

Copy:
    ld a, [hli]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, Copy
    ret

WriteLines:
    ld a, [hli]
    and a
    ret z
    ld d, a
    ld a, [hli]
    ld e, a
    ld a, [hli]
    ld c, a
    ld b, 0
    call Copy
    jr WriteLines

; Convert the pressed edges from Down/Up/Left/Right to channel bits 1/0/2/3.
PollPad:
    ld a, P1F_GET_DPAD
    ldh [rP1], a
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    cpl
    and $0f
    ld b, a
    ld a, P1F_GET_NONE
    ldh [rP1], a
    ldh a, [hLastPad]
    cpl
    and b
    ld c, a
    ld a, b
    ldh [hLastPad], a
    call GetMutedChannelsMask
    bit 2, c
    jr z, .down
    xor 1
.down:
    bit 3, c
    jr z, .left
    xor 2
.left:
    bit 1, c
    jr z, .right
    xor 4
.right:
    bit 0, c
    jr z, .done
    xor 8
.done:
    jp SetMutedChannelsMask

; Each meter is a 2x2 tile block, with a distinct tile for muted voices.
DrawMeters:
    call GetMutedChannelsMask
    ld b, a
    ld c, LOW(hShadowNR12)
    ld hl, $9800 + 11 * 32 + 4
.loop:
    srl b
    ld a, MUTE_TILE
    jr c, .draw
    ldh a, [c]
    and $0e
    jr z, .blank
    add a
    add BALL_TILE
.draw:
    ld [hli], a
    add 2
    ld [hl], a
    ld de, 32
    add hl, de
    inc a
    ld [hld], a
    sub 2
    ld [hl], a
    jr .next
.blank:
    ld [hli], a
    ld [hl], a
    ld de, 32
    add hl, de
    ld [hld], a
    ld [hl], a
.next:
    ld de, 3 - 32
    add hl, de
    inc c
    ld a, c
    cp LOW(hShadowNR42) + 1
    jr nz, .loop
    ret

Palette:
    dw $3006, $4cce, $61b1, $7fff
    dw $3006, $4cce, $61b1, $3ff6
PaletteEnd:

Tiles:
    INCBIN "ui/font.bin"
DEF BALL_TILE EQU (@ - Tiles) / 16
    INCBIN "ui/ball.bin"
DEF PAD_TILE EQU (@ - Tiles) / 16
    INCBIN "ui/udlr.bin"
DEF MUTE_TILE EQU (@ - Tiles) / 16
    INCBIN "ui/mute.bin"
TilesEnd:

MACRO centered
    ASSERT STRLEN(\2) <= 20
    DEF pos = $9800 + 32 * \1 + (20 - STRLEN(\2)) / 2
    db HIGH(pos), LOW(pos), STRLEN(\2), \2
    PURGE pos
ENDM

Labels:
    centered 1, "D-PAD HERO"
    FOR row, 2
        db $99, $24 + row * 32, 11
        FOR channel, 4
            db PAD_TILE + channel * 4 + row, PAD_TILE + channel * 4 + row + 2
            IF channel < 3
                db 0
            ENDC
        ENDR
    ENDR
    centered 14, "D-PAD TO MUTE"
    centered 16, "MADE IN NORWAY"
    db 0
