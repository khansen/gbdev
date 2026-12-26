SECTION "Title", ROM0[$134]
    db "SNOWBRO 027", 0, 0, 0, 0, $80

DEF Song EQUS "house_song"
INCLUDE "player.inc"

SECTION "Music", ROM0
DefaultWavRam:
    db $11, $11, $11, $11, $88, $88, $88, $88
    db $cc, $cc, $ff, $ff, $ff, $ff, $ff, $ff

INCLUDE "song.s"
INCLUDE "song.inc"

SECTION "Credits", ROM0
Credits:
    centered 3, "HOUSE OF THE"
    centered 4, "RISING SUN"
    centered 6, "TRADITIONAL"
    db 0
