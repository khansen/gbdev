INCLUDE "hardware.inc"
INCLUDE "sound-engine.inc"

def SOUND_STATUS_PAUSED equ 4
def SOUND_STATUS_PENDING_AUDTERM equ 5

if def(SOUND_ENGINE_MUTE_ROUTING)
    assert !def(SOUND_ENGINE_ENABLE_PAUSE) && !def(SOUND_ENGINE_ENABLE_SFX)
endc

EXPORT StartSong
EXPORT UpdateSound
if def(SOUND_ENGINE_ENABLE_PAUSE)
EXPORT PauseMusic
EXPORT UnpauseMusic
endc
EXPORT GetMutedChannelsMask
EXPORT SetMutedChannelsMask
if def(SOUND_ENGINE_ENABLE_STOP)
EXPORT StopSound
endc
if def(SOUND_ENGINE_ENABLE_PAUSE)
EXPORT QueueSoundOutputMask
EXPORT SilenceSoundOutput
EXPORT RestoreSoundOutput
endc
if def(SOUND_ENGINE_ENABLE_SFX)
EXPORT PlayTrack0SFX
EXPORT PlayTrack1SFX
EXPORT PlayTrack2SFX
EXPORT PlayTrack3SFX
endc
if def(SOUND_ENGINE_ENABLE_PATTERN_ROW_CALLBACK)
EXPORT SetPatternRowCallback
endc
if def(SOUND_ENGINE_ENABLE_PREROLL)
EXPORT hSoundPrerollRowsRemaining
endc
EXPORT hShadowNR12
EXPORT hShadowNR22
EXPORT hShadowNR32
EXPORT hShadowNR42
EXPORT hMasterVol

SECTION "Sound HRAM", HRAM

hInstrumentTable: dw
hPatternTable: dw
hOrder: dw
if def(SOUND_ENGINE_ENABLE_PATTERN_ROW_CALLBACK)
hPatternRowCallback: dw
endc
hMasterVol: db
hShadowNR12: db
hShadowNR22: db
hShadowNR32: db
hShadowNR42: db
if def(SOUND_ENGINE_ENABLE_PAUSE) || def(SOUND_ENGINE_MUTE_ROUTING)
hShadowAUDTERM: db
endc
if def(SOUND_ENGINE_ENABLE_PAUSE)
hPendingAUDTERM: db
endc
hSoundStatus: db
if def(ROM_START_DELAY)
hRomStartDelay: db
endc
if def(SOUND_ENGINE_ENABLE_PREROLL)
hSoundPrerollRowsRemaining: db
endc

SECTION "Sound WRAM", WRAM0, ALIGN[8]

assert (@ & $ff) == 0
wTracks:
    ds Track_SIZEOF * NUM_MUSIC_TRACKS
if def(SOUND_ENGINE_ENABLE_SFX)
wSFXTracks::
    ds Track_SIZEOF * NUM_SFX_TRACKS
endc

SECTION "Sound Engine", ROM0

; Extracted from games/d-pad-hero/main.s.

; HL = pointer to song
StartSong:
if def(ROM_START_DELAY)
    ld a, ROM_START_DELAY
    ldh [hRomStartDelay], a
endc
    ld b, NUM_MUSIC_TRACKS
    ld de, wTracks + Track_Order_Pos
    .music_track_loop:
    ld a, [hli] ; order pos
    ld [de], a ; Track_Order_Pos
    cp a, $ff ; channel not in use?
    jr z, .skip
    ld a, [hli] ; speed
if !def(NO_SONG_SPEED_ADJUSTMENT)
    dec a
endc
    ; slow it down by 8x - useful for debugging
    ; sla a
    ; sla a
    ; sla a
    .skip:
    ld c, a
    inc de ; Track_Effect_Kind
    xor a, a
    ld [de], a ; Track_Effect_Kind
    dec de ; Track_Order_Pos
    dec de ; Track_Pattern_Ptr (hi)
    dec de ; Track_Pattern_Ptr (lo)
    dec de ; Track_Pattern_RowStatus
    dec de ; Track_Pattern_Row
    xor a, a
    ld [de], a ; Track_Pattern_Row
    dec de ; Track_Pattern_RowCount
    inc a ; 1
    ld [de], a ; Track_Pattern_RowCount
    dec de ; Track_Tick
    ld a, c ; speed
    dec a
    ld [de], a ; Track_Tick
    dec de ; Track_Speed
    inc a
    ld [de], a ; Track_Speed
    ld a, e
    add a, Track_MasterVol - Track_Speed
    ld e, a
    xor a, a
    ld [de], a ; Track_MasterVol
    inc de
    ld [de], a ; Track_PeriodIndex
    inc de
    ld a, $ff
    ld [de], a ; Track_PeriodLo
    inc de
    ld a, $7f
    ld [de], a ; Track_PeriodHi
    inc de ; Track_Square_DutyCtrl
    inc de ; Track_Envelope_Phase
    xor a, a
    ld [de], a ; Track_Envelope_Phase
    ld a, e
    add a, Track_SIZEOF - Track_Envelope_Phase + Track_Order_Pos
    ld e, a
    dec b
    jr nz, .music_track_loop
    ; Instrument table
    ld a, [hli]
    ldh [hInstrumentTable], a
    ld a, [hli]
    ldh [hInstrumentTable+1], a
    ; Pattern table
    ld a, [hli]
    ldh [hPatternTable], a
    ld a, [hli]
    ldh [hPatternTable+1], a
    ; HL now points to order data
    ld a, l
    ldh [hOrder], a
    ld a, h
    ldh [hOrder+1], a

if def(SOUND_ENGINE_ENABLE_SFX)
    ; clear SFX tracks (set speed to $ff)
    ld b, NUM_SFX_TRACKS
    ld a, e
    sub a, Track_Order_Pos
    .sfx_track_loop:
    ld e, a
    ld a, $ff
    ld [de], a ; Track_Speed
    ld a, e
    add a, Track_SIZEOF
    dec b
    jr nz, .sfx_track_loop
endc

    ld a, $f0
    ldh [hMasterVol], a
    ld a, $ff
if def(SOUND_ENGINE_ENABLE_PAUSE) || def(SOUND_ENGINE_MUTE_ROUTING)
    ldh [hShadowAUDTERM], a
endc
    ldh [rAUDTERM], a
    xor a
    ldh [hSoundStatus], a ; unmute all channels
if def(SOUND_ENGINE_ENABLE_PREROLL)
    ldh [hSoundPrerollRowsRemaining], a ; default is to start right away
endc
    ret

if def(SOUND_ENGINE_ENABLE_PAUSE)
PauseMusic:
    ldh a, [hSoundStatus]
    set 4, a ; set paused bit
    ldh [hSoundStatus], a
    ret

UnpauseMusic:
    ldh a, [hSoundStatus]
    res 4, a ; clear paused bit
    ldh [hSoundStatus], a
    ret
endc

GetMutedChannelsMask:
    ldh a, [hSoundStatus]
    and %00001111
    ret

; A = channel mute bit mask
SetMutedChannelsMask:
    and %00001111
    ld b, a
    ldh a, [hSoundStatus]
    and %11110000
    or b
    ldh [hSoundStatus], a
if def(SOUND_ENGINE_MUTE_ROUTING)
; Mask both stereo outputs without changing the song's panning.
ApplyMusicRouting:
    call GetMutedChannelsMask
    ld b, a
    swap a
    or b
    cpl
    ld b, a
    ldh a, [hShadowAUDTERM]
    and b
    ldh [rAUDTERM], a
endc
    ret

if def(SOUND_ENGINE_ENABLE_PAUSE)
; A = NR51 output routing mask to apply after the next UpdateSound render.
; The normal shadow is preserved, so pause/resume routing is unaffected.
QueueSoundOutputMask:
    ldh [hPendingAUDTERM], a
    ldh a, [hSoundStatus]
    set SOUND_STATUS_PENDING_AUDTERM, a
    ldh [hSoundStatus], a
    ret

SilenceSoundOutput:
    xor a
    ldh [rAUDTERM], a
    ldh a, [hSoundStatus]
    res SOUND_STATUS_PENDING_AUDTERM, a
    ldh [hSoundStatus], a
    ret

RestoreSoundOutput:
    ldh a, [hSoundStatus]
    res SOUND_STATUS_PENDING_AUDTERM, a
    ldh [hSoundStatus], a
    ldh a, [hShadowAUDTERM]
    ldh [rAUDTERM], a
    ret
endc

if def(SOUND_ENGINE_ENABLE_STOP)
StopSound:
    ld b, NUM_TRACKS
    ld hl, wTracks + Track_Speed
    ld de, Track_SIZEOF
    ld a, $ff
    .stop_tracks:
    ld [hl], a ; Track_Speed
    add hl, de
    dec b
    jr nz, .stop_tracks

    xor a
    ldh [hMasterVol], a
    ldh [hShadowNR12], a
    ldh [hShadowNR22], a
    ldh [hShadowNR32], a
    ldh [hShadowNR42], a
    ldh [hSoundStatus], a
if def(SOUND_ENGINE_ENABLE_PREROLL)
    ldh [hSoundPrerollRowsRemaining], a
endc
    ldh [rNR12], a
    ldh [rNR22], a
    ldh [rNR32], a
    ldh [rNR42], a
    ldh [rNR30], a
    ld a, $ff
    ldh [rNR13], a
    ldh [rNR23], a
    ldh [rNR33], a
    ldh [rNR43], a
    ld a, $7f
    ldh [rNR14], a
    ldh [rNR24], a
    ldh [rNR34], a
    ldh [rNR44], a
    ret
endc

if def(SOUND_ENGINE_ENABLE_SFX)
; A = SFX (pattern) number
; Destroys: HL, A
PlayTrack0SFX:
    ld hl, wTracks + (NUM_MUSIC_TRACKS + 0)*Track_SIZEOF + Track_Order_Pos
    ld [hl], a ; Track_Order_Pos
    ld l, (NUM_MUSIC_TRACKS + 0)*Track_SIZEOF + Track_Speed
__PlaySFX: ; HL = Track_Speed
    ld a, 7 ; default SFX speed (pattern data can use set speed effect to override)
    ld [hli], a ; Track_Speed
    dec a
    ld [hli], a ; Track_Tick
    xor a
    ld [hli], a ; Track_Pattern_RowCount
    dec a ; $ff
    ld [hl], a ; Track_Pattern_Row
    ret

; A = SFX (pattern) number
; Destroys: HL, A
PlayTrack1SFX:
    ld hl, wTracks + (NUM_MUSIC_TRACKS + 1)*Track_SIZEOF + Track_Order_Pos
    ld [hl], a ; Track_Order_Pos
    ld l, (NUM_MUSIC_TRACKS + 1)*Track_SIZEOF + Track_Speed
    jr __PlaySFX

; A = SFX (pattern) number
; Destroys: HL, A
PlayTrack2SFX:
    ld hl, wTracks + (NUM_MUSIC_TRACKS + 2)*Track_SIZEOF + Track_Order_Pos
    ld [hl], a ; Track_Order_Pos
    ld l, (NUM_MUSIC_TRACKS + 2)*Track_SIZEOF + Track_Speed
    jr __PlaySFX

; A = SFX (pattern) number
; Destroys: HL, A
PlayTrack3SFX:
    ld hl, wTracks + (NUM_MUSIC_TRACKS + 3)*Track_SIZEOF + Track_Order_Pos
    ld [hl], a ; Track_Order_Pos
    ld l, (NUM_MUSIC_TRACKS + 3)*Track_SIZEOF + Track_Speed
    jr __PlaySFX
endc

UpdateSound:
if def(ROM_START_DELAY)
    ldh a, [hRomStartDelay]
    or a
    jr z, .ready
    dec a
    ldh [hRomStartDelay], a
    ret
.ready:
endc
;    call UpdateSampleData
    ld b, 0 ; track index
    ld hl, wTracks; + Track_SIZEOF
if def(SOUND_ENGINE_ENABLE_PAUSE)
    ldh a, [hSoundStatus]
    bit SOUND_STATUS_PAUSED, a ; music paused?
if def(SOUND_ENGINE_ENABLE_SFX)
    jr z, .loop
    ; only process SFX tracks
    ld b, NUM_MUSIC_TRACKS
    ld hl, wTracks + NUM_MUSIC_TRACKS * Track_SIZEOF
else
    ret nz
endc
endc
    .loop:
    ld a, [hli] ; Track_Speed
    cp a, $ff   ; is track used?
    jr nz, .process_track
    .go_next_track:
    ld de, Track_SIZEOF - 1
    add hl, de
    jp .next_track
    .process_track:
    inc [hl]    ; Track_Tick
    cp a, [hl]  ; speed == tick?
    jr z, .next_row
    inc l ; Track_Pattern_RowCount
    .continue_after_preroll_processing:
    inc l ; Track_Pattern_Row
    inc l ; Track_Pattern_RowStatus
    jp .mixer_tick
    .next_row:
if def(SOUND_ENGINE_ENABLE_PATTERN_ROW_CALLBACK)
    push hl
    call PatternRowCallbackTrampoline
    pop hl
endc
    xor a, a
    ld [hli], a ; Track_Tick
if def(SOUND_ENGINE_ENABLE_PREROLL)
    ldh a, [hSoundPrerollRowsRemaining]
    or a, a ; is there a preroll to process?
    jr z, .no_preroll ; skip if not
if def(SOUND_ENGINE_ENABLE_SFX)
    bit 2, b
    jr nz, .no_preroll ; no preroll for SFX tracks
endc
    bit 0, b
    jr nz, .continue_after_preroll_processing ; preroll is only decremented on channel 0
    bit 1, b
    jr nz, .continue_after_preroll_processing ; preroll is only decremented on channel 0
    dec a
    ldh [hSoundPrerollRowsRemaining], a
    jr nz, .continue_after_preroll_processing ; preroll not done
    ; preroll finished - carry on!
    .no_preroll:
endc
    ld a, [hli] ; Track_Pattern_RowCount
    inc [hl]    ; Track_Pattern_Row
    cp a, [hl]  ; rowCount == row?
    jr z, .end_of_pattern
    jr .no_new_pattern
    .end_of_pattern:
    push hl ; Track_Pattern_Row
    xor a, a
    ld [hli], a ; Track_Pattern_Row = 0
    inc l ; Track_Pattern_Ptr (lo)
    inc l ; Track_Pattern_Ptr (hi)
    inc l ; Track_Order_Pos
    .pre_order_loop:
    ld a, [hl] ; Track_Order_Pos
if def(SOUND_ENGINE_ENABLE_SFX)
    bit 2, b ; SFX track (4-7)?
    jr nz, .is_sfx_order_pos
endc
    ; music track 0-3
    ld c, a
    ldh a, [hOrder]
    add a, c
    ld e, a
    ldh a, [hOrder+1]
    adc a, 0
    ld d, a
    .order_fetch_loop:
    ld a, [de] ; order byte
    inc de
    inc [hl] ; Track_Order_Pos
    cp a, $f0 ; $f0 > a?
    jr nc, .order_special
    ; pattern number
    add a, a ; pattern number * 2
    ld c, a
    ldh a, [hPatternTable+1]
    adc a, 0
    ld d, a
    ldh a, [hPatternTable]
    .10:
    add a, c
    ld e, a
    jr nc, .skip_inc_d
    inc d
    .skip_inc_d:
    ld a, [de]
    dec l ; Track_Pattern_Ptr (hi)
    dec l ; Track_Pattern_Ptr (lo)
    ld [hli], a ; Track_Pattern_Ptr (lo)
    inc de
    ld c, a
    ld a, [de]
    ld [hl-], a ; Track_Pattern_Ptr (hi)
    ld e, c
    ld d, a
    ld a, [de] ; row count
    inc de
    call IncPatternPtr
    pop hl ; Track_Pattern_Row
    dec l ; Track_Pattern_RowCount
    ld [hli], a ; Track_Pattern_RowCount
    inc l ; Track_Pattern_RowStatus
    jr .fetch_row_status
if def(SOUND_ENGINE_ENABLE_SFX)
    .is_sfx_order_pos:
    bit 7, a ; end of SFX?
    jr nz, .is_sfx_end
    add a, a ; pattern number * 2
    ld c, a
    ld a, HIGH(SFXPatternTable)
    adc a, 0
    ld d, a
    ld [hl], $ff ; Track_Order_Pos - on the next end of pattern, we will satisfy the "end of SFX" condition above
    ld a, LOW(SFXPatternTable)
    jr .10
    .is_sfx_end:
    ; set track speed to $ff to mark as unused
    pop hl ; Track_Pattern_Row
    dec l ; Track_Pattern_RowCount
    dec l ; Track_Tick
    dec l ; Track_Speed
    ld a, $ff
    ld [hli], a ; Track_Speed
    push hl ; Track_Tick
    ld de, -(NUM_MUSIC_TRACKS * Track_SIZEOF) + Track_PeriodIndex - Track_Tick
    add hl, de
    set 7, [hl] ; set trigger flag
    pop hl ; Track_Tick
    jp .go_next_track
endc
    .order_special:
    ; TODO: implement order commands. Assume $fe for now
    ld a, [de] ; order byte
    ld [hl], a ; Track_Order_Pos
    jr .pre_order_loop
    .no_new_pattern:
    ld a, [hli] ; Track_Pattern_Row
    and a, 7
    jr nz, .check_row_status
    ; prepare to fetch row status
    inc l ; Track_Pattern_Ptr (lo)
    ld a, [hli] ; Track_Pattern_Ptr (lo)
    ld e, a
    ld a, [hl-] ; Track_Pattern_Ptr (hi)
    ld d, a
    dec l ; Track_Pattern_RowStatus
    .fetch_row_status:
    ; HL = Track_Pattern_RowStatus
    ; DE = pattern data ptr
    ; fetch row status for upcoming 8 rows
    ld a, [de] ; pattern byte
    inc de
    ld [hli], a ; Track_Pattern_RowStatus
    call IncPatternPtr
    dec l ; Track_Pattern_RowStatus
    .check_row_status:
    ; HL = Track_Pattern_RowStatus
    srl [hl] ; Track_Pattern_RowStatus
    jr c, .process_pattern_data
    jp .mixer_tick
    .process_pattern_data:
    ; HL = Track_Pattern_RowStatus
    dec l ; Track_Pattern_Row
    ld a, [hli] ; Track_Pattern_Row
    inc l ; Track_Pattern_Ptr (lo)
    and a, 7
    jr z, .pattern_fetch_loop
    ; for rows not multiple of 8, DE does not yet contain pattern data ptr because we didn't fetch row status byte
    ld a, [hli] ; Track_Pattern_Ptr (lo)
    ld e, a
    ld a, [hl-] ; Track_Pattern_Ptr (hi)
    ld d, a
    .pattern_fetch_loop:
    ; HL = Track_Pattern_Ptr (lo)
    ; DE = pattern data ptr
    ld a, [de] ; pattern byte
    inc de
    call IncPatternPtr
    cp a, $b0 ; $b0 > a? (is it an effect or a command?)
    jr c, .is_note
    cp a, $c0 ; a < $c0? (is it a set instrument command?)
    jr c, .is_set_instrument_command
    cp a, $d0 ; a < $d0? (is it a set speed command?)
    jr c, .is_set_speed_command
    cp a, $e0 ; a < $e0? (is it a set volume command?)
    jr c, .is_set_volume_command
    cp a, $f0 ; $f0 > a? (is it a command ( >= $f0)?)
    jr nc, .is_other_command
    ; set effect and param
    and a, $f
    push hl ; Track_Pattern_Ptr (lo)
    jr z, .skip_inc ; effect = 0 --> no parameter byte
    call IncPatternPtr
    .skip_inc:
    inc l ; Track_Pattern_Ptr (hi)
    inc l ; Track_Order_Pos
    inc l ; Track_Effect_Kind
    ld [hli], a ; Track_Effect_Kind
    or a, a
    jr z, .skip_effect_init
    ; A cut counts from this command, even on a held note. Other
    ; effects share this byte and can carry their phase across rows.
    cp a, CUT_EFFECT
    jr nz, .read_effect_param
    inc l ; Track_Effect_Pos
    ld [hl], 0
    dec l ; Track_Effect_Param
    .read_effect_param:
    ld a, [de] ; pattern byte: effect param
    inc de
    ld [hl], a ; Track_Effect_Param
    .skip_effect_init:
    pop hl ; Track_Pattern_Ptr (lo)
    jr .pattern_fetch_loop
    .is_set_instrument_command:
    and a, $f ; instrument in lower 4 bits
    call SetInstrument
    jr .pattern_fetch_loop
    .is_set_speed_command:
    and a, $f ; new speed - 1 in lower 4 bits
    inc a
    call SetSpeed
    jr .pattern_fetch_loop
    .is_set_volume_command:
    and a, $f
    swap a ; new volume in upper 4 bits
    or a, 1 ; indicates that volume was explicitly set
    push hl ; Track_Pattern_Ptr (lo)
    push de
    ld de, Track_MasterVol - Track_Pattern_Ptr
    add hl, de
    ld [hl], a ; Track_MasterVol
    pop de ; pattern data ptr
    pop hl ; Track_Pattern_Ptr (lo)
    jr .pattern_fetch_loop
    .is_other_command:
    and a, $f
    call GoPatternCommand
    jr c, .pattern_fetch_loop
    dec l ; Track_Pattern_RowStatus
    jr .mixer_tick
    .is_note:
    push hl ; Track_Pattern_Ptr (lo)
    ld c, a ; save note
    inc l ; Track_Pattern_Ptr (hi)
    inc l ; Track_Order_Pos
    inc l ; Track_Effect_Kind
    ld a, [hli] ; Track_Effect_Kind
    ld d, a
    inc l ; skip Track_Effect_Param
    ; clear effect state
    xor a, a
    ld [hli], a ; Track_Effect_Pos
    ld [hli], a ; Track_Effect_Portamento_TargetPeriodLo
    ld [hli], a ; Track_Effect_Portamento_TargetPeriodHi
    ld a, [hl] ; Track_MasterVol
    srl a
    jr c, .skip ; CF=1 if the volume has been overridden by a previous volume command
    ld a, $78
    .skip:
    sla a
    ld [hli], a ; Track_MasterVol
    inc l ; Track_PeriodLo
    inc l ; Track_PeriodHi
    inc l ; Track_Square_DutyCtrl
    inc l ; Track_Envelope_Phase
    ld a, ENV_RESET
    ld [hl-], a ; Track_Envelope_Phase
    ld a, d ; effect kind
    cp a, PORTAMENTO_EFFECT
    jr z, .init_slide
    ; no slide, set new period immediately
    push hl ; Track_Square_DutyCtrl
    ld hl, PeriodTable
    ld a, c
    add a, a ; note * 2
    ld e, a
    ld d, 0
    add hl, de
    ld a, [hli] ; period lo
    ld d, a
    ld a, [hl] ; period hi
    pop hl ; Track_Square_DutyCtrl
    dec l ; Track_PeriodHi
    ld [hl-], a ; Track_PeriodHi
    ld a, d
    ld [hl-], a ; Track_PeriodLo
    ld a, c
    or a, $80 ; trigger channel
    ld [hli], a ; Track_PeriodIndex
    inc l ; Track_PeriodHi
    inc l ; Track_Square_DutyCtrl
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $0c ; initial counter
    srl a
    srl a
    ld c, a
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $fc
    or a, c ; copy initial counter to current counter
    ld [hl], a ; Track_Square_DutyCtrl
    pop hl ; Track_Pattern_Ptr (lo)
    dec l ; Track_Pattern_RowStatus
    jr .mixer_tick
    .init_slide:
    dec l ; Track_PeriodHi
    dec l ; Track_PeriodLo
    dec l ; Track_PeriodIndex
    ld a, [hl] ; Track_PeriodIndex
    cp a, c ; CF = slide direction (0=down,1=up)
    ld a, c
    ld [hl], a ; Track_PeriodIndex
    ld c, $40
    rl c ; bit 7 = 1 (active), bit 0 = direction
    push hl ; Track_PeriodIndex
    ld hl, PeriodTable
    add a, a ; note * 2
    ld e, a
    ld d, 0
    add hl, de
    ld a, [hli] ; period lo
    ld d, a
    ld a, [hl] ; period hi
    pop hl ; Track_PeriodIndex
    dec l ; Track_MasterVol
    dec l ; Track_Effect_Portamento_TargetPeriodHi
    ld [hl-], a ; Track_Effect_Portamento_TargetPeriodHi
    ld a, d
    ld [hl-], a ; Track_Effect_Portamento_TargetPeriodLo
    ld [hl], c ; Track_Effect_Portamento_Ctrl
    pop hl ; Track_Pattern_Ptr (lo)
    dec l ; Track_Pattern_RowStatus
    .mixer_tick:
    ; hl points to Track_Pattern_RowStatus
    ; update effect
    ld de, Track_Effect_Kind - Track_Pattern_RowStatus
    add hl, de
    ld a, [hli] ; Track_Effect_Kind
    call EffectTick
    ; update envelope
    ld de, Track_Envelope_Phase - Track_Effect_Param
    add hl, de ; Track_Envelope_Phase
    call EnvelopeTick
    ld de, Track_SIZEOF - Track_Envelope_Phase
    add hl, de ; next track
    .next_track:
    inc b
    ld a, b
    cp a, NUM_TRACKS
    jp nz, .loop

    ; write to audio hw regs
    call RenderChannel1
    call RenderChannel2
    call RenderChannel3
    call RenderChannel4
if def(SOUND_ENGINE_ENABLE_PAUSE)
    ; Apply pending sound output mask, if any
    ldh a, [hSoundStatus]
    bit SOUND_STATUS_PENDING_AUDTERM, a
    ret z
    res SOUND_STATUS_PENDING_AUDTERM, a
    ldh [hSoundStatus], a
    ldh a, [hPendingAUDTERM]
    ldh [rAUDTERM], a
endc
    ret

; HL = Track_Pattern_Ptr (lo)
IncPatternPtr:
    inc [hl] ; Track_Pattern_Ptr (lo)
    ret nz
    inc l ; Track_Pattern_Ptr (hi)
    inc [hl] ; Track_Pattern_Ptr (hi)
    dec l ; Track_Pattern_Ptr (lo)
    ret

RenderChannel1:
if def(SOUND_ENGINE_ENABLE_SFX)
    ld hl, wTracks + NUM_MUSIC_TRACKS*Track_SIZEOF + Track_Speed
    ld a, [hl] ; Track_Speed
    cp a, $ff  ; is SFX track used?
    ld l, Track_Square_DutyCtrl
    jr z, .10
    ld l, Track_Square_DutyCtrl + NUM_MUSIC_TRACKS*Track_SIZEOF ; render SFX
    .10:
if def(SOUND_ENGINE_ENABLE_PAUSE)
    jr nz, .render_selected_track
    ldh a, [hSoundStatus]
    bit SOUND_STATUS_PAUSED, a ; music paused?
    ret nz
    .render_selected_track:
endc
else
    ld hl, wTracks + Track_Square_DutyCtrl
endc
    ; NR11
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $03
    ld a, [hl] ; Track_Square_DutyCtrl
    jr nz, .write_nr11 ; if counter is non-zero, use duty from bits 6-7
    ; use duty from bits 4-5
    sla a
    sla a
    .write_nr11:
    and $c0
    ldh [rNR11], a

    ; NR12
    ld a, l ; Track_Square_DutyCtrl
    add a, Track_Envelope_Vol - Track_Square_DutyCtrl
    ld l, a
    ld a, [hl] ; Track_Envelope_Vol
    swap a
    and a, $f
    push af
    ld a, l ; Track_Envelope_Vol
    add a, Track_MasterVol - Track_Envelope_Vol
    ld l, a ; Track_MasterVol
    pop af
    or a, [hl] ; Track_MasterVol
    ld e, a
    ld d, 0
    push hl ; Track_MasterVol
    ld hl, VolumeTable
    add hl, de
    ld b, [hl] ; envelope volume scaled according to track volume (0..F)
    ldh a, [hMasterVol]
    or a, b
    ld e, a
    ld hl, VolumeTable
    add hl, de
    ld c, [hl] ; computed track volume scaled according to master volume (0..F)
    pop hl ; Track_MasterVol
    ld a, l ; Track_MasterVol
    add a, Track_PeriodIndex - Track_MasterVol
    ld l, a ; Track_PeriodIndex
    ld a, c ; computed volume
    bit 7, [hl] ; Track_PeriodIndex - check trigger flag
    jr z, .adjust_volume
    ; thanks to https://gbdev.gg8.se/wiki/articles/Gameboy_sound_hardware
    ldh [hShadowNR12], a
    swap a ; initial channel volume in upper 4 bits
    or a, $8
    ldh [rNR12], a
    jr .write_nr13
    .adjust_volume:
    ld b, a ; new volume
    ldh a, [hShadowNR12] ; old volume
    cp a, b
    jr z, .write_nr13 ; jump if no change in volume
    jr nc, .decrease_volume ; old volume > new volume
    ; increase volume
    ld c, a ; old volume
    ld a, b ; new volume
    ldh [hShadowNR12], a ; new volume
    sub a, c ; new volume - old volume
    ld b, a ; number of increments
    ld a, $8
    .inc_volume_loop:
    ldh [rNR12], a
    dec b
    jr nz, .inc_volume_loop
    jr .write_nr13
    .decrease_volume:
    ld c, a ; old volume
    ld a, b ; new volume
    ldh [hShadowNR12], a ; new volume
    sub a, c ; new volume - old volume
    add a, 16
    ld b, a ; number of increments
    ld a, $8
    .dec_volume_loop:
    ldh [rNR12], a
    dec b
    jr nz, .dec_volume_loop
    .write_nr13:
if !def(SOUND_ENGINE_MUTE_ROUTING)
if def(SOUND_ENGINE_ENABLE_SFX)
    ld a, l ; Track_PeriodIndex
    cp a, NUM_MUSIC_TRACKS*Track_SIZEOF
    jr nc, .not_muted ; SFX tracks cannot be muted
endc
    ldh a, [hSoundStatus]
    bit 0, a
    jr z, .not_muted
    .is_muted:
    ld a, $ff
    ldh [rNR13], a
    ld a, $7f
    jr .write_nr14
    .not_muted:
endc
    ; NR13
    inc l ; Track_PeriodLo
    ld a, [hli] ; Track_PeriodLo
    ldh [rNR13], a
    ; NR14
    ld a, [hl-] ; Track_PeriodHi
    dec l ; Track_PeriodIndex
    .write_nr14:
    bit 7, [hl] ; Track_PeriodIndex - check trigger flag
    jr z, .no_trigger
    or a, $80
    res 7, [hl] ; Track_PeriodIndex - reset trigger flag
    .no_trigger:
    ldh [rNR14], a

    .update_square_duty:
    inc l ; Track_PeriodLo
    inc l ; Track_PeriodHi
    inc l ; Track_Square_DutyCtrl
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $03
    jr z, .skip_duty_update
    dec a ; decrement counter
    ld c, a
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $fc
    or a, c ; update counter
    ld [hl], a ; Track_Square_DutyCtrl
    .skip_duty_update:
    ret

RenderChannel3:
if def(SOUND_ENGINE_ENABLE_SFX)
    ld hl, wTracks + (NUM_MUSIC_TRACKS + 2)*Track_SIZEOF + Track_Speed
    ld a, [hl] ; Track_Speed
    cp a, $ff  ; is SFX track used?
    ld l, Track_Envelope_Vol + Track_SIZEOF*2
    jr z, .10
    ld l, Track_Envelope_Vol + (NUM_MUSIC_TRACKS + 2)*Track_SIZEOF ; render SFX
    .10:
if def(SOUND_ENGINE_ENABLE_PAUSE)
    jr nz, .render_selected_track
    ldh a, [hSoundStatus]
    bit SOUND_STATUS_PAUSED, a ; music paused?
    ret nz
    .render_selected_track:
endc
else
    ld hl, wTracks + Track_Envelope_Vol + Track_SIZEOF*2
endc
    ; NR32
    ld a, [hl] ; Track_Envelope_Vol
    swap a
    and a, $f
    push af
    ld a, l ; Track_Envelope_Vol
    add a, Track_MasterVol - Track_Envelope_Vol
    ld l, a ; Track_MasterVol
    pop af
    or a, [hl] ; Track_MasterVol
    ld e, a
    ld d, 0
    push hl ; Track_MasterVol
    ld hl, VolumeTable
    add hl, de
    ld b, [hl] ; envelope volume scaled according to track volume (0..F)
    ldh a, [hMasterVol]
    or a, b
    ld e, a
    ld hl, VolumeTable
    add hl, de
    ld a, [hl] ; computed track volume scaled according to master volume (0..F)
    pop hl ; Track_MasterVol
    ldh [hShadowNR32], a
    swap a
    srl a ; volume in bits 6-5
    and a, $60
    jr z, .write_nr32 ; mute (no sound)
    bit 5, a
    jr z, .write_nr32 ; 50% volume
    xor a, $40 ; 100% or 25% volume
    .write_nr32:
    ldh [rNR32], a
if !def(SOUND_ENGINE_MUTE_ROUTING)
if def(SOUND_ENGINE_ENABLE_SFX)
    ld a, l ; Track_MasterVol
    cp a, NUM_MUSIC_TRACKS*Track_SIZEOF
    jr nc, .not_muted ; SFX tracks cannot be muted
endc
    ldh a, [hSoundStatus]
    bit 2, a
    jr z, .not_muted
    .is_muted:
    ld a, $ff
    ldh [rNR33], a
    ld a, $7f
    jr .write_nr34
    .not_muted:
endc
    ; NR33
    inc l ; Track_PeriodIndex
    inc l ; Track_PeriodLo
    ld a, [hli] ; Track_PeriodLo
    ldh [rNR33], a
    ; NR34
    ld a, [hl-] ; Track_PeriodHi
    dec l ; Track_PeriodIndex
    .write_nr34:
    bit 7, [hl] ; Track_PeriodIndex - check trigger flag
    jr z, .no_trigger
    ; DMG can corrupt the first 4 bytes of wave RAM when CH3 is retriggered
    ; while active. Stop and re-enable CH3 first; this is harmless on CGB.
    push af
    xor a
    ldh [rNR30], a
    ld a, $80
    ldh [rNR30], a
    pop af
    or a, $80
    res 7, [hl] ; Track_PeriodIndex - reset trigger flag
    .no_trigger:
    ldh [rNR34], a
    ret

RenderChannel2:
if def(SOUND_ENGINE_ENABLE_SFX)
    ld hl, wTracks + (NUM_MUSIC_TRACKS + 1)*Track_SIZEOF + Track_Speed
    ld a, [hl] ; Track_Speed
    cp a, $ff  ; is SFX track used?
    ld l, Track_Square_DutyCtrl + Track_SIZEOF
    jr z, .10
    ld l, Track_Square_DutyCtrl + (NUM_MUSIC_TRACKS + 1)*Track_SIZEOF ; render SFX
    .10:
if def(SOUND_ENGINE_ENABLE_PAUSE)
    jr nz, .render_selected_track
    ldh a, [hSoundStatus]
    bit SOUND_STATUS_PAUSED, a ; music paused?
    ret nz
    .render_selected_track:
endc
else
    ld hl, wTracks + Track_Square_DutyCtrl + Track_SIZEOF
endc
    ; NR21
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $03
    ld a, [hl] ; Track_Square_DutyCtrl
    jr nz, .write_nr21 ; if counter is non-zero, use duty from bits 6-7
    ; use duty from bits 4-5
    sla a
    sla a
    .write_nr21:
    and $c0
    ldh [rNR21], a

    ; NR22
    ld a, l ; Track_Square_DutyCtrl
    add a, Track_Envelope_Vol - Track_Square_DutyCtrl
    ld l, a
    ld a, [hl] ; Track_Envelope_Vol
    swap a
    and a, $f
    push af
    ld a, l ; Track_Envelope_Vol
    add a, Track_MasterVol - Track_Envelope_Vol
    ld l, a ; Track_MasterVol
    pop af
    or a, [hl] ; Track_MasterVol
    ld e, a
    ld d, 0
    push hl ; Track_MasterVol
    ld hl, VolumeTable
    add hl, de
    ld b, [hl] ; envelope volume scaled according to track volume (0..F)
    ldh a, [hMasterVol]
    or a, b
    ld e, a
    ld hl, VolumeTable
    add hl, de
    ld c, [hl] ; computed track volume scaled according to master volume (0..F)
    pop hl ; Track_MasterVol
    ld a, l ; Track_MasterVol
    add a, Track_PeriodIndex - Track_MasterVol
    ld l, a ; Track_PeriodIndex
    ld a, c ; computed volume
    bit 7, [hl] ; Track_PeriodIndex - check trigger flag
    jr z, .adjust_volume
    ; thanks to https://gbdev.gg8.se/wiki/articles/Gameboy_sound_hardware
    ldh [hShadowNR22], a
    swap a ; initial channel volume in upper 4 bits
    or a, $8
    ldh [rNR22], a
    jr .write_nr23
    .adjust_volume:
    ld b, a ; new volume
    ldh a, [hShadowNR22] ; old volume
    cp a, b
    jr z, .write_nr23 ; jump if no change in volume
    jr nc, .decrease_volume ; old volume > new volume
    ; increase volume
    ld c, a ; old volume
    ld a, b ; new volume
    ldh [hShadowNR22], a ; new volume
    sub a, c ; new volume - old volume
    ld b, a ; number of increments
    ld a, $8
    .inc_volume_loop:
    ldh [rNR22], a
    dec b
    jr nz, .inc_volume_loop
    jr .write_nr23
    .decrease_volume:
    ld c, a ; old volume
    ld a, b ; new volume
    ldh [hShadowNR22], a ; new volume
    sub a, c ; new volume - old volume
    add a, 16
    ld b, a ; number of increments
    ld a, $8
    .dec_volume_loop:
    ldh [rNR22], a
    dec b
    jr nz, .dec_volume_loop
    .write_nr23:
if !def(SOUND_ENGINE_MUTE_ROUTING)
if def(SOUND_ENGINE_ENABLE_SFX)
    ld a, l ; Track_PeriodIndex
    cp a, NUM_MUSIC_TRACKS*Track_SIZEOF
    jr nc, .not_muted ; SFX tracks cannot be muted
endc
    ldh a, [hSoundStatus]
    bit 1, a
    jr z, .not_muted
    .is_muted:
    ld a, $ff
    ldh [rNR23], a
    ld a, $7f
    jr .write_nr24
    .not_muted:
endc
    ; NR23
    inc l ; Track_PeriodLo
    ld a, [hli] ; Track_PeriodLo
    ldh [rNR23], a
    ; NR24
    ld a, [hl-] ; Track_PeriodHi
    dec l ; Track_PeriodIndex
    .write_nr24:
    bit 7, [hl] ; Track_PeriodIndex - check trigger flag
    jr z, .no_trigger
    or a, $80
    res 7, [hl] ; Track_PeriodIndex - reset trigger flag
    .no_trigger:
    ldh [rNR24], a

    .update_square_duty:
    inc l ; Track_PeriodLo
    inc l ; Track_PeriodHi
    inc l ; Track_Square_DutyCtrl
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $03
    jr z, .skip_duty_update
    dec a ; decrement counter
    ld c, a
    ld a, [hl] ; Track_Square_DutyCtrl
    and a, $fc
    or a, c ; update counter
    ld [hl], a ; Track_Square_DutyCtrl
    .skip_duty_update:
    ret

RenderChannel4:
if def(SOUND_ENGINE_ENABLE_SFX)
    ld hl, wTracks + (NUM_MUSIC_TRACKS + 3)*Track_SIZEOF + Track_Speed
    ld a, [hl] ; Track_Speed
    cp a, $ff  ; is SFX track used?
    ld l, Track_Envelope_Vol + Track_SIZEOF*3
    jr z, .10
    ld l, Track_Envelope_Vol + (NUM_MUSIC_TRACKS + 3)*Track_SIZEOF ; render SFX
    .10:
if def(SOUND_ENGINE_ENABLE_PAUSE)
    jr nz, .render_selected_track
    ldh a, [hSoundStatus]
    bit SOUND_STATUS_PAUSED, a ; music paused?
    ret nz
    .render_selected_track:
endc
else
    ld hl, wTracks + Track_Envelope_Vol + Track_SIZEOF*3
endc
    ; NR42
    ld a, [hl] ; Track_Envelope_Vol
    swap a
    and a, $f
    push af
    ld a, l ; Track_Envelope_Vol
    add a, Track_MasterVol - Track_Envelope_Vol
    ld l, a ; Track_MasterVol
    pop af
    or a, [hl] ; Track_MasterVol
    ld e, a
    ld d, 0
    push hl ; Track_MasterVol
    ld hl, VolumeTable
    add hl, de
    ld b, [hl] ; envelope volume scaled according to track volume (0..F)
    ldh a, [hMasterVol]
    or a, b
    ld e, a
    ld hl, VolumeTable
    add hl, de
    ld c, [hl] ; computed track volume scaled according to master volume (0..F)
    pop hl ; Track_MasterVol
    ld a, l ; Track_MasterVol
    add a, Track_PeriodIndex - Track_MasterVol
    ld l, a ; Track_PeriodIndex
    ld a, c ; computed volume
    bit 7, [hl] ; Track_PeriodIndex - check trigger flag
    jr z, .adjust_volume
    ; thanks to https://gbdev.gg8.se/wiki/articles/Gameboy_sound_hardware
    ldh [hShadowNR42], a
    swap a ; initial channel volume in upper 4 bits
    or a, $8
    ldh [rNR42], a
    jr .write_nr43
    .adjust_volume:
    ld b, a ; new volume
    ldh a, [hShadowNR42] ; old volume
    cp a, b
    jr z, .write_nr43 ; jump if no change in volume
    jr nc, .decrease_volume ; old volume > new volume
    ; increase volume
    ld c, a ; old volume
    ld a, b ; new volume
    ldh [hShadowNR42], a ; new volume
    sub a, c ; new volume - old volume
    ld b, a ; number of increments
    ld a, $8
    .inc_volume_loop:
    ldh [rNR42], a
    dec b
    jr nz, .inc_volume_loop
    jr .write_nr43
    .decrease_volume:
    ld c, a ; old volume
    ld a, b ; new volume
    ldh [hShadowNR42], a ; new volume
    sub a, c ; new volume - old volume
    add a, 16
    ld b, a ; number of increments
    ld a, $8
    .dec_volume_loop:
    ldh [rNR42], a
    dec b
    jr nz, .dec_volume_loop
    .write_nr43:
if !def(SOUND_ENGINE_MUTE_ROUTING)
if def(SOUND_ENGINE_ENABLE_SFX)
    ld a, l ; Track_PeriodIndex
    cp a, NUM_MUSIC_TRACKS*Track_SIZEOF
    jr nc, .not_muted ; SFX tracks cannot be muted
endc
    ldh a, [hSoundStatus]
    bit 3, a
    jr z, .not_muted
    .is_muted:
    ld a, $ff
    ldh [rNR43], a
    ld a, $7f
    jr .write_nr44
    .not_muted:
endc
    ; NR43
    inc l ; Track_PeriodLo
    ld a, [hli] ; Track_PeriodLo
    ld c, a
    ld a, [hli] ; Track_PeriodHi
    sla c
    rla
    sla c
    rla
    sla c
    rla
    ; Bits 5..10 of the 11-bit period. StartSong uses $7fff until the
    ; first note, and effects can also leave upper bits set.
    and a, $3f
    ld e, a
    ld d, HIGH(NR43Values)
    ld a, [de]
    bit 7, [hl] ; Track_Square_DutyCtrl (LFSR width)
    jr z, .no_regular_output
    or a, 8 ; 1 = 7-bit
    .no_regular_output:
    ; On DMG, writing NR43 can perturb CH4 even when the value is unchanged.
    ld b, a
    ldh a, [rNR43]
    cp a, b
    jr z, .skip_nr43_write
    ld a, b
    ldh [rNR43], a
    .skip_nr43_write:
    ; NR44
    xor a, a
    dec l ; Track_PeriodHi
    dec l ; Track_PeriodLo
    dec l ; Track_PeriodIndex
    .write_nr44:
    bit 7, [hl] ; Track_PeriodIndex - check trigger flag
    jr z, .no_trigger
    or a, $80
    res 7, [hl] ; Track_PeriodIndex - reset trigger flag
    .no_trigger:
    ldh [rNR44], a
    ret

GoPatternCommand:
    push de
    push hl
    rst $28
dw .set_instr     ; 0
dw .release       ; 1
dw .set_speed     ; 2
dw .end_row       ; 3
dw .pan_left      ; 4
dw .pan_center    ; 5
dw .pan_right     ; 6
dw .set_global_vol ; 7

    .set_instr:
    pop hl ; Track_Pattern_Ptr (lo)
    pop de ; pattern data ptr
    ld a, [de] ; instrument
    inc de
    call IncPatternPtr
    call SetInstrument
    scf ; CF=1 signals keep processing pattern data
    ret

    .release:
    pop hl ; Track_Pattern_Ptr (lo)
    push hl
    ld de, Track_Envelope_Hold - Track_Pattern_Ptr
    add hl, de
    ld [hl], 1 ; Track_Envelope_Hold
    pop hl ; Track_Pattern_Ptr (lo)
    pop de ; pattern data ptr
    scf ; CF=1 signals keep processing pattern data
    ret

    .set_speed:
    pop hl ; Track_Pattern_Ptr (lo)
    pop de ; pattern data ptr
    ld a, [de] ; new speed
    inc de
    call IncPatternPtr
    call SetSpeed
    scf ; CF=1 signals keep processing pattern data
    ret

    .end_row: ; this command is used when there is no note for the row, only commands
    pop hl ; Track_Pattern_Ptr (lo)
    push hl
    ld de, Track_MasterVol - Track_Pattern_Ptr
    add hl, de
    ld a, [hl] ; Track_MasterVol
    and $fe
    ld [hl], a ; Track_MasterVol
    pop hl ; Track_Pattern_Ptr (lo)
    pop de ; pattern data ptr
    scf
    ccf ; CF=0 signals end of pattern data processing
    ret

    .pan_left:
if def(SOUND_ENGINE_ENABLE_PAUSE) || def(SOUND_ENGINE_MUTE_ROUTING)
    ld hl, hShadowAUDTERM
else
    ld hl, rAUDTERM
endc
    ld a, b
    or a
    jr z, .pan_track_0_left
    dec a
    jr z, .pan_track_1_left
    dec a
    jr z, .pan_track_2_left
    ; pan track 3 left
    res 3, [hl]
    set 7, [hl]
    jr .done_panning
    .pan_track_0_left:
    res 0, [hl]
    set 4, [hl]
    jr .done_panning
    .pan_track_1_left:
    res 1, [hl]
    set 5, [hl]
    jr .done_panning
    .pan_track_2_left:
    res 2, [hl]
    set 6, [hl]
    .done_panning:
if def(SOUND_ENGINE_ENABLE_PAUSE)
    ldh a, [hSoundStatus]
    bit SOUND_STATUS_PAUSED, a
    jr nz, .skip_audterm_write
    ldh a, [hShadowAUDTERM]
    ldh [rAUDTERM], a
    .skip_audterm_write:
elif def(SOUND_ENGINE_MUTE_ROUTING)
    push bc
    call ApplyMusicRouting
    pop bc
endc
    pop hl ; Track_Pattern_Ptr (lo)
    pop de ; pattern data ptr
    scf ; CF=1 signals keep processing pattern data
    ret

    .pan_center:
if def(SOUND_ENGINE_ENABLE_PAUSE) || def(SOUND_ENGINE_MUTE_ROUTING)
    ld hl, hShadowAUDTERM
else
    ld hl, rAUDTERM
endc
    ld a, b
    or a
    jr z, .pan_track_0_center
    dec a
    jr z, .pan_track_1_center
    dec a
    jr z, .pan_track_2_center
    ; pan track 3 center
    set 3, [hl]
    set 7, [hl]
    jr .done_panning
    .pan_track_0_center:
    set 0, [hl]
    set 4, [hl]
    jr .done_panning
    .pan_track_1_center:
    set 1, [hl]
    set 5, [hl]
    jr .done_panning
    .pan_track_2_center:
    set 2, [hl]
    set 6, [hl]
    jr .done_panning

    .pan_right:
if def(SOUND_ENGINE_ENABLE_PAUSE) || def(SOUND_ENGINE_MUTE_ROUTING)
    ld hl, hShadowAUDTERM
else
    ld hl, rAUDTERM
endc
    ld a, b
    or a
    jr z, .pan_track_0_right
    dec a
    jr z, .pan_track_1_right
    dec a
    jr z, .pan_track_2_right
    ; pan track 3 right
    res 7, [hl]
    set 3, [hl]
    jr .done_panning
    .pan_track_0_right:
    res 4, [hl]
    set 0, [hl]
    jr .done_panning
    .pan_track_1_right:
    res 5, [hl]
    set 1, [hl]
    jr .done_panning
    .pan_track_2_right:
    res 6, [hl]
    set 2, [hl]
    jr .done_panning

.set_global_vol:
    pop hl ; Pattern_Ptr (lo)
    pop de ; pattern data ptr
    ld a, [de] ; new global vol (0..F)
    inc de
    swap a ; new volume in upper 4 bits
    ldh [hMasterVol], a
    call IncPatternPtr
    scf ; CF=1 signals keep processing pattern data
    ret

; A = instrument
; preserves DE and HL
SetInstrument:
    push de
    push hl ; Track_Pattern_Ptr (lo)
    sla a
    sla a
    sla a ; each instrument is 8 bytes long
    ld c, a
if def(SOUND_ENGINE_ENABLE_SFX)
    bit 2, b ; SFX track (4-7)?
    jr nz, .is_sfx_track
endc
    ; music track (0-3) - use the song's instrument table
    ldh a, [hInstrumentTable]
    add a, c
    ld e, a
    ldh a, [hInstrumentTable+1]
    .10:
    adc a, 0
    ld d, a
    ld a, l
    add a, Track_Envelope_Ptr - Track_Pattern_Ptr
    ld l, a
    ld a, [de] ; 0 - envelope lo
    inc de
    ld [hli], a ; Track_Envelope_Ptr (lo)
    ld a, [de] ; 1 - envelope hi
    inc de
    ld [hl], a ; Track_Envelope_Ptr (hi)
    ld a, l
    sub a, Track_Envelope_Ptr+1 - Track_Effect_Kind
    ld l, a
    inc de ; 2 - unused
    ld a, [de] ; 3 - effect kind
    inc de
    ld [hli], a ; Track_Effect_Kind
    ld a, [de] ; 4 - effect param
    inc de
    ld [hl], a ; Track_Effect_Param
    ld a, l
    add a, Track_Square_DutyCtrl - Track_Effect_Param
    ld l, a
    ld a, [de] ; 5 - duty
    ld [hl], a ; Track_Square_DutyCtrl
    pop hl ; Track_Pattern_Ptr (lo)
    pop de ; pattern data ptr
    ret
if def(SOUND_ENGINE_ENABLE_SFX)
    .is_sfx_track:
    ld a, LOW(SFXInstrumentTable)
    add a, c
    ld e, a
    ld a, HIGH(SFXInstrumentTable)
    jr .10
endc

; A = new speed
; preserves DE and HL
SetSpeed:
    push de
    push hl
if def(SOUND_ENGINE_ENABLE_SFX)
    bit 2, b ; SFX track (4-7)?
    jr nz, .is_sfx_track
endc
    ; $ff marks a disabled channel with no order list.
    push bc
    ld c, a
    ld b, NUM_MUSIC_TRACKS
    ld hl, wTracks + Track_Speed
    ld de, Track_SIZEOF
    .loop:
    ld a, [hl]
    cp a, $ff
    jr z, .next
    ld [hl], c
    .next:
    add hl, de
    dec b
    jr nz, .loop
    pop bc
    .done:
    pop hl ; Track_Pattern_Ptr (lo)
    pop de ; pattern data ptr
    ret
if def(SOUND_ENGINE_ENABLE_SFX)
    .is_sfx_track:
    ld hl, wTracks + Track_Speed + NUM_MUSIC_TRACKS*Track_SIZEOF
    ld de, Track_SIZEOF
    bit 0, b
    jr z, .skip_add
    add hl, de
    .skip_add:
    bit 1, b
    jr z, .skip_add_2
    add hl, de
    add hl, de
    .skip_add_2:
    ld [hl], a ; Track_Speed
    jr .done
endc

; A = effect kind, HL = Track_Effect_Param
EffectTick:
    push hl ; Track_Effect_Param
    rst $28
dw .null_tick         ; 0
dw .slide_up_tick     ; 1
dw .slide_down_tick   ; 2
dw .portamento_tick   ; 3
dw .vibrato_tick      ; 4
dw .arpeggio_tick     ; 5
dw .volume_slide_tick ; 6
dw .tremolo_tick      ; 7
dw .cut_tick          ; 8
dw .pulsemod_tick     ; 9

    .null_tick:
    pop hl ; Track_Effect_Param
    ret

    .slide_up_tick:
; slide up by adding slide amount to period value
    pop hl ; Track_Effect_Param
    push hl
    ld c, [hl] ; Track_Effect_Param
    ld a, l ; Track_Effect_Param
    add a, Track_PeriodLo - Track_Effect_Param
    ld l, a
    ld a, [hl] ; Track_PeriodLo
    add a, c
    ld [hli], a ; Track_PeriodLo
    jr nc, .slide_skip_inc
    ld a, [hl] ; Track_PeriodHi
    cp a, 7
    jr z, .clamp_slide_up
    inc [hl] ; Track_PeriodHi
    .slide_skip_inc:
    pop hl ; Track_Effect_Param
    ret
    .clamp_slide_up:
    dec l ; Track_PeriodLo
    ld [hl], $ff ; Track_PeriodLo
    pop hl ; Track_Effect_Param
    ret

    .slide_down_tick:
; slide up by subtracting slide amount from period value
    pop hl ; Track_Effect_Param
    push hl
    ld c, [hl] ; Track_Effect_Param
    ld a, l ; Track_Effect_Param
    add a, Track_PeriodLo - Track_Effect_Param
    ld l, a
    ld a, [hl] ; Track_PeriodLo
    sub a, c
    ld [hli], a ; Track_PeriodLo
    jr nc, .slide_skip_dec
    ld a, [hl] ; Track_PeriodHi
    or a, a
    jr z, .clamp_slide_down
    dec [hl] ; Track_PeriodHi
    .slide_skip_dec:
    pop hl ; Track_Effect_Param
    ret
    .clamp_slide_down:
    dec l ; Track_PeriodLo
    ld [hl], a ; Track_PeriodLo
    pop hl ; Track_Effect_Param
    ret

    .portamento_tick:
    pop hl ; Track_Effect_Param
    push hl
    ld a, [hli] ; Track_Effect_Param
    ld c, a
    ld a, [hli] ; Track_Effect_Portamento_Ctrl
    bit 7, a
    jr z, .portamento_exit
    srl a ; CF = direction (0=down, 1=up)
    ld a, [hli] ; Track_Effect_Portamento_TargetPeriodLo
    ld e, a ; save target period lo
    ld a, [hli] ; Track_Effect_Portamento_TargetPeriodHi
    ld d, a
    inc l ; Track_PeriodIndex
    inc l ; Track_PeriodLo
    ld a, [hl] ; Track_PeriodLo
    jr nc, .portamento_down
    ; slide up (add delta to current period value)
    add a, c
    ld [hli], a ; Track_PeriodLo
    ld a, [hl] ; Track_PeriodHi
    adc a, 0
    ld [hl-], a ; Track_PeriodHi
    ld c, a ; save periodhi
    ; check if target period has been reached (current period >= target period)
    ld a, [hl] ; Track_PeriodLo
    sub a, e ; subtract targetperiodlo
    ld a, c ; periodhi
    sbc a, d ; subtract targetperiodhi
    jr nc, .portamento_done
    .portamento_exit:
    pop hl ; Track_Effect_Param
    ret
    .portamento_down:
    ; slide down (subtract delta from current period value)
    sub a, c
    ld [hli], a ; Track_PeriodLo
    ld a, [hl] ; Track_PeriodHi
    sbc a, 0
    ld [hl-], a ; Track_PeriodHi
    ld c, a ; save periodhi
    ; check if target period has been reached (current period <= target period)
    ld a, [hl] ; Track_PeriodLo
    sub a, e ; subtract targetperiodlo
    ld a, c ; periodhi
    sbc a, d ; subtract targetperiodhi
    jr nc, .portamento_exit
    .portamento_done:
    ; set final period
    ld a, e
    ld [hli], a ; Track_PeriodLo
    ld [hl], d ; Track_PeriodHi
    ; halt
    pop hl ; Track_Effect_Param
    inc l ; Track_Effect_Portamento_Ctrl
    xor a, a
    ld [hl-], a ; Track_Effect_Portamento_Ctrl
    ret

    .vibrato_tick:
    pop hl ; Track_Effect_Param
    push hl
    ; reset period value
    ld a, l
    add a, Track_PeriodIndex - Track_Effect_Param
    ld l, a
    ld a, [hli] ; Track_PeriodIndex
    add a, a ; note * 2
    add a, LOW(PeriodTable)
    ld e, a
    ld d, HIGH(PeriodTable)
    ld a, [de]
    ld [hli], a ; Track_PeriodLo
    inc de
    ld a, [de]
    ld [hl], a ; Track_PeriodHi
    pop hl ; Track_Effect_Param
    inc l ; Track_Effect_Pos
    ; get sine value
    ld a, [hl-] ; Track_Effect_Pos
    and a, $1f
    ld de, VibratoTable
    add a, e
    ld e, a
    ld a, [de] ; sine value
    ld c, a
    ; *** convert sine value to real delta freq, according to vibrato depth ***
    ld a, [hli] ; Track_Effect_Param
    and a, $0f ; VibratoDepth in lower 4 bits
    jr z, .vib_advance
    ld e, a
    ld d, 0
    xor a, a
    ; this loop performs SineValue*VibratoDepth, putting result in DA
    .loop:
    add a, c
    jr nc, .skip_inc
    inc d
    .skip_inc:
    dec e
    jr nz, .loop
    ; compute (SineValue*VibratoDepth)/128
    sla a
    ld a, d
    rla
    ld c, a
    ld a, [hl] ; Track_Effect_Pos
    push hl
    and a, $20
    jr z, .vib_add
    ; subtract c from period
    ld a, l
    add a, Track_PeriodLo - Track_Effect_Pos
    ld l, a
    ld a, [hl] ; Track_PeriodLo
    sub a, c
    ld [hli], a ; Track_PeriodLo
    jr nc, .vib_done
    dec [hl] ; Track_PeriodHi
    jr .vib_done
    .vib_add:
    ; add c to period
    ld a, l
    add a, Track_PeriodLo - Track_Effect_Pos
    ld l, a
    ld a, [hl] ; Track_PeriodLo
    add a, c
    ld [hli], a ; Track_PeriodLo
    jr nc, .vib_done
    inc [hl] ; Track_PeriodHi
    .vib_done:
    pop hl ; Track_Effect_Pos
    .vib_advance:
    ld a, [hl-] ; Track_Effect_Pos
    ld c, a
    ld a, [hli] ; Track_Effect_Param
    swap a
    and a, $f ; vibrato speed
    add a, c
    ld [hl-], a ; Track_Effect_Pos
    ret

    .arpeggio_tick:
    pop hl ; Track_Effect_Param
    push hl
    ld a, [hli] ; Track_Effect_Param
    ld c, a
    ld a, [hl] ; Track_Effect_Pos
    ld d, a
    inc a
    cp a, 6
    jr c, .skip
    xor a, a
    .skip:
    ld [hli], a ; Track_Effect_Pos
    inc l ; Track_Effect_VibratoCounter
    inc l ; Track_Effect_MasterVol
    inc l ; Track_PeriodIndex
    ld a, d ; pos (0-5)
    srl a
    or a, a
    jr z, .set_period ; use base note
    dec a
    jr z, .use_mid_note
    ; use top note
    ld a, c
    and $0f
    jr .set_period
    .use_mid_note:
    ld a, c
    swap a
    and $0f
    .set_period:
    add a, [hl] ; Track_PeriodIndex
    inc l
    add a, a ; note * 2
    add a, LOW(PeriodTable)
    ld e, a
    ld d, HIGH(PeriodTable)
    ld a, [de]
    ld [hli], a ; Track_PeriodLo
    inc de
    ld a, [de]
    ld [hl], a ; Track_PeriodHi
    pop hl ; Track_Effect_Param
    ret

    .volume_slide_tick:
    pop hl ; Track_Effect_Param
    ld a, [hl] ; Track_Effect_Param
    cp a, $10
    jr c, .sub_volume
    ; add to volume
    swap a
    and a, $f
    sla a
    sla a ; delta * 4
    ld c, a
    push hl ; Track_Effect_Param
    ld de, Track_MasterVol - Track_Effect_Param
    add hl, de
    ld a, [hl] ; Track_MasterVol
    add a, c
    jr nc, .set_volume
    ld a, $fc ; max volume
    jr .set_volume
    .sub_volume:
    sla a
    sla a ; delta * 4
    ld c, a
    push hl ; Track_Effect_Param
    ld de, Track_MasterVol - Track_Effect_Param
    add hl, de
    ld a, [hl] ; Track_MasterVol
    sub a, c
    jr nc, .set_volume
    xor a, a
    .set_volume:
    ld [hl], a ; Track_MasterVol
    pop hl ; Track_Effect_Param
    ret

    .tremolo_tick:
    pop hl ; Track_Effect_Param
    ; TODO: implement tremolo
    ret

    .cut_tick:
    pop hl ; Track_Effect_Param
    ld a, [hli] ; Track_Effect_Param
    ld c, a
    ld a, [hl] ; Track_Effect_Pos
    cp a, c
    inc a
    ld [hl-], a ; Track_Effect_Pos
    ret c
    ; cut! (set volume to 0)
    push hl ; Track_Effect_Param
    ld a, l ; Track_Effect_Param
    add a, Track_MasterVol - Track_Effect_Param
    ld l, a ; Track_MasterVol
    ld [hl], 0 ; Track_MasterVol
    pop hl ; Track_Effect_Param
    ret

    .pulsemod_tick:
    pop hl ; Track_Effect_Param
    ; TODO: implement pulsemod
    ret

; HL = Track_Envelope_Phase
EnvelopeTick:
    ld a, [hl] ; Track_Envelope_Phase
    rla
    jr c, .init    ; $80
    rla
    jr c, .process ; $40
    rla
    jr c, .sustain ; $20
    ret

    .init:
    push hl ; Track_Envelope_Phase
    srl [hl] ; Track_Envelope_Phase = $40
    inc l ; Track_Envelope_Ptr (lo)
    ld a, [hli] ; Track_Envelope_Ptr (lo)
    ld e, a
    ld a, [hli] ; Track_Envelope_Ptr (hi)
    ld d, a
    ld [hl], 0 ; Track_Envelope_Pos = 0
    .init_vol:
    ; HL = Track_Envelope_Pos
    ld a, [de] ; 1st byte = start volume
    inc de
    inc [hl] ; Track_Envelope_Pos
    inc l ; Track_Envelope_Vol
    ld [hli], a ; Track_Envelope_Vol
    .point_init:
    ; HL = Track_Envelope_Step
    ld a, [de] ; fetch envelope byte
    inc de
    cp a, $ff ; end of envelope reached?
    jr z, .env_end
    ; point OK, set 3-tuple (step, dest, hold)
    ld [hli], a ; Track_Envelope_Step
    ld a, [de]
    inc de
    ld [hli], a ; Track_Envelope_Dest
    ld a, [de]
    inc de
    ld [hl], a ; Track_Envelope_Hold
    ld a, l
    sub a, Track_Envelope_Hold - Track_Envelope_Pos
    ld l, a
    inc [hl] ; Track_Envelope_Pos
    inc [hl] ; Track_Envelope_Pos
    inc [hl] ; Track_Envelope_Pos
    pop hl ; Track_Envelope_Phase
    jr .process
    .env_end:
    ld a, [de]
    cp a, $ff ; definitely end?
    jr z, .env_stop
    ; loop the envelope from the given offset
    ld c, a
    ld a, l
    sub a, Track_Envelope_Step - Track_Envelope_Ptr
    ld l, a
    ld a, [hli] ; Track_Envelope_Ptr (lo)
    ld e, a
    ld a, [hli] ; Track_Envelope_Ptr (hi)
    ld d, a
    ld a, c
    ld [hli], a ; Track_Envelope_Pos
    inc l ; Track_Envelope_Step
    add a, e
    ld e, a
    jr nc, .point_init
    inc d
    jr .point_init
    .env_stop:
    pop hl ; Track_Envelope_Phase
    ld [hl], 0 ; Track_Envelope_Phase
    ret

    .sustain:
    push hl ; Track_Envelope_Phase
    sla [hl] ; Track_Envelope_Phase = process (speculative)
    ld a, l
    add a, Track_Envelope_Hold - Track_Envelope_Phase
    ld l, a
    ld a, [hl] ; Track_Envelope_Hold
    cp a, $ff ; hold forever?
    jr z, .keep_sustaining
    dec [hl] ; Track_Envelope_Hold -= 1
    jr nz, .keep_sustaining
    jr .next_point
    .keep_sustaining:
    pop hl ; Track_Envelope_Phase
    srl [hl] ; Track_Envelope_Phase = sustain
    ret

    .process:
    push hl ; Track_Envelope_Phase
    ld a, l
    add a, Track_Envelope_Vol - Track_Envelope_Phase
    ld l, a
    ld a, [hli] ; Track_Envelope_Vol
    push af ; save vol
    ld a, [hli] ; Track_Envelope_Step
    ld c, a ; save step
    pop af ; vol
    cp a, [hl] ; Track_Envelope_Dest > Vol?
    jr nc, .sub_volume
    ; add step to vol
    add a, c
    jr c, .reached_dest
    cp a, [hl] ; Track_Envelope_Dest > new vol?
    jr z, .reached_dest
    jr nc, .reached_dest
    dec l ; Track_Envelope_Step
    dec l ; Track_Envelope_Vol
    ld [hl], a ; Track_Envelope_Vol
    pop hl ; Track_Envelope_Phase
    ret
    .sub_volume:
    ; subtract step from volume
    sub a, c
    jr c, .reached_dest
    cp a, [hl] ; Track_Envelope_Dest > new vol?
    jr z, .reached_dest
    jr c, .reached_dest
    dec l ; Track_Envelope_Step
    dec l ; Track_Envelope_Vol
    ld [hl], a ; Track_Envelope_Vol
    pop hl ; Track_Envelope_Phase
    ret
    .reached_dest:
    ld a, [hl-] ; Track_Envelope_Dest
    dec l ; Track_Envelope_Vol
    ld [hli], a ; Track_Envelope_Vol = dest
    inc l ; Track_Envelope_Dest
    inc l ; Track_Envelope_Hold
    ld a, [hl] ; Track_Envelope_Hold
    or a, a
    jr z, .next_point
    pop hl ; Track_Envelope_Phase
    srl [hl] ; phase = sustain
    ret
    .next_point:
    ; HL = Track_Envelope_Hold
    ld a, l ; Track_Envelope_Hold
    sub a, Track_Envelope_Hold - Track_Envelope_Ptr
    ld l, a
    ld a, [hli] ; Track_Envelope_Ptr (lo)
    ld e, a
    ld a, [hli] ; Track_Envelope_Ptr (hi)
    ld d, a
    ld a, [hli] ; Track_Envelope_Pos
    add a, e
    ld e, a
    jr nc, .skip_inc
    inc d
    .skip_inc:
    inc l ; Track_Envelope_Step
    jp .point_init

if def(SOUND_ENGINE_ENABLE_PATTERN_ROW_CALLBACK)
; HL = callback address
; The callback will receive the channel number in register B.
; The callback must preserve registers BC, DE.
SetPatternRowCallback:
    ld a, l
    ldh [hPatternRowCallback], a
    ld a, h
    ldh [hPatternRowCallback+1], a
    ret

PatternRowCallbackTrampoline:
    ldh a, [hPatternRowCallback]
    ld l, a
    ldh a, [hPatternRowCallback+1]
    ld h, a
    or a, l
    ret z ; exit if no callback is set
    jp hl
endc

SECTION "Sound Engine Tables", ROM0, ALIGN[8]

VolumeTable:
db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00      ; MasterVol = 0
db $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$01      ; 1
db $00,$00,$00,$00,$00,$00,$00,$00,$01,$01,$01,$01,$01,$01,$01,$02      ; 2
db $00,$00,$00,$00,$00,$01,$01,$01,$01,$01,$02,$02,$02,$02,$02,$03      ; 3
db $00,$00,$00,$00,$01,$01,$01,$01,$02,$02,$02,$02,$03,$03,$03,$04      ; ..
db $00,$00,$00,$01,$01,$01,$02,$02,$02,$03,$03,$03,$04,$04,$04,$05
db $00,$00,$00,$01,$01,$02,$02,$02,$03,$03,$04,$04,$04,$05,$05,$06
db $00,$00,$00,$01,$01,$02,$02,$03,$03,$04,$04,$05,$05,$06,$06,$07
db $00,$00,$01,$01,$02,$02,$03,$03,$04,$04,$05,$05,$06,$06,$07,$08
db $00,$00,$01,$01,$02,$03,$03,$04,$04,$05,$06,$06,$07,$07,$08,$09
db $00,$00,$01,$02,$02,$03,$04,$04,$05,$06,$06,$07,$08,$08,$09,$0A
db $00,$00,$01,$02,$02,$03,$04,$05,$05,$06,$07,$08,$08,$09,$0A,$0B
db $00,$00,$01,$02,$03,$04,$04,$05,$06,$07,$08,$08,$09,$0A,$0B,$0C
db $00,$00,$01,$02,$03,$04,$05,$06,$06,$07,$08,$09,$0A,$0B,$0C,$0D
db $00,$00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E
db $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F

NR43Values:
assert LOW(NR43Values) == 0
db $f7,$f3,$e5,$d7,$e3,$d5,$e2,$c7 ; 0-7
db $d3,$c5,$d2,$b7,$b6,$b5,$d1,$a7 ; 8-15
db $a6,$a5,$c1,$97,$a3,$95,$a2,$87 ; 16-23
db $86,$85,$92,$77,$76,$75,$74,$67 ; 24-31
db $66,$65,$81,$57,$63,$55,$71,$47 ; 32-39
db $53,$45,$52,$37,$43,$35,$60,$27 ; 40-47
db $33,$25,$41,$17,$16,$15,$14,$07 ; 48-55
db $13,$05,$04,$03,$02,$01,$00,$00 ; 56-63

assert @ - NR43Values == 64

; ProTracker sine table
VibratoTable:
db $00,$18,$31,$4A,$61,$78,$8D,$A1
db $B4,$C5,$D4,$E0,$EB,$F4,$FA,$FD
db $FF,$FD,$FA,$F4,$EB,$E0,$D4,$C5
db $B4,$A1,$8D,$78,$61,$4A,$31,$18

PeriodTable:
dw $02d,$09d,$107,$16b,$1ca,$223,$277,$2c7,$312,$359,$39c,$3db ; 0-11
dw $417,$44f,$484,$4b6,$4e5,$512,$53c,$564,$589,$5ad,$5ce,$5ee ; 12-23
dw $60c,$628,$642,$65b,$673,$689,$69e,$6b2,$6c5,$6d7,$6e7,$6f7 ; 24-35
dw $706,$714,$721,$72e,$73a,$745,$74f,$759,$763,$76c,$774,$77c ; 36-47
dw $783,$78a,$791,$797,$79d,$7a3,$7a8,$7ad,$7b2,$7b6,$7ba,$7be ; 48-59
dw $7c2,$7c5,$7c9,$7cc,$7cf,$7d2,$7d4,$7d7,$7d9,$7db,$7dd,$7df ; 60-71
