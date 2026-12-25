.DELETE_ON_ERROR:

CC = wla-gb
CFLAGS = -o
LD = wlalink
LDFLAGS = -S

PROGRAM = LiveAndLearn
SHARED_GB_LIB := ../../lib/gb
SONG_XM := song.xm
GBS_TITLE := Live and Learn
GBS_ASSEMBLER := wla-gb

$(PROGRAM).gb: $(PROGRAM).o
	$(LD) $(LDFLAGS) linkfile $@
	$(ROM_DELAY_STAMP)

$(PROGRAM).o: main.s song.s song.inc hardware.inc ball.bin flag.bin font.bin
	$(CC) $(ROM_DELAY_FLAG) $(CFLAGS) $@ main.s
	$(ROM_DELAY_STAMP)

SONG_ASM := --asm=wla-dx
include $(SHARED_GB_LIB)/song.mk

.PHONY: clean

clean:
	rm -f $(ROM_DELAY_FILES) $(PROGRAM).gbs $(PROGRAM).o $(PROGRAM).gb

ifneq ($(filter gbs,$(MAKECMDGOALS)),)
include $(SHARED_GB_LIB)/gbs.mk
endif

ROM_START_OBJ := $(PROGRAM).o
include $(SHARED_GB_LIB)/rom-start.mk
