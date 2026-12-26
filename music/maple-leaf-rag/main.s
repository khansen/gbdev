SECTION "Title", ROM0[$134]
    db "SNOWBRO 026", 0, 0, 0, 0, $80

DEF Song EQUS "maple_song"
INCLUDE "player.inc"

SECTION "Music", ROM0
DefaultWavRam:
    db $11, $11, $11, $11, $88, $88, $88, $88
    db $cc, $cc, $ff, $ff, $ff, $ff, $ff, $ff

INCLUDE "song.s"
INCLUDE "song.inc"

SECTION "Credits", ROM0
Credits:
    centered 3, "MAPLE LEAF"
    centered 4, "RAG"
    centered 6, "SCOTT JOPLIN"
    db 0
