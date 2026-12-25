.DELETE_ON_ERROR:

CC = wla-gb
CFLAGS = -o
LD = wlalink
LDFLAGS = -S

PROGRAM = RisaFuranku420
SHARED_GB_LIB := ../../lib/gb
SONG_XM := song.xm
GBS_TITLE := Risa Furanku 420
GBS_ASSEMBLER := wla-gb

$(PROGRAM).gb: $(PROGRAM).o
	$(LD) $(LDFLAGS) linkfile $@
	$(ROM_DELAY_STAMP)

$(PROGRAM).o: main.s song.s song.inc hardware.inc ball.bin flag.bin font.bin bust.bin katakana.bin
	$(CC) $(ROM_DELAY_FLAG) $(CFLAGS) $@ main.s
	$(ROM_DELAY_STAMP)

SONG_ASM := --asm=wla-dx
include $(SHARED_GB_LIB)/song.mk

.PHONY: clean

clean:
	rm -f $(ROM_DELAY_FILES) $(PROGRAM).gbs $(PROGRAM).o $(PROGRAM).gb $(PROGRAM).sym

ifneq ($(filter gbs,$(MAKECMDGOALS)),)
include $(SHARED_GB_LIB)/gbs.mk
endif

ROM_START_OBJ := $(PROGRAM).o
include $(SHARED_GB_LIB)/rom-start.mk
