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

$(PROGRAM).o: main.s song.s song.inc hardware.inc ball.bin flag.bin font.bin
	$(CC) $(CFLAGS) $@ main.s

song.inc: $(SONG_XM) instruments.txt
	xm2gb --instruments-map=instruments.txt $< > $@

.PHONY: clean

clean:
	rm -f $(PROGRAM).gbs $(PROGRAM).o $(PROGRAM).gb

ifneq ($(filter gbs,$(MAKECMDGOALS)),)
include $(SHARED_GB_LIB)/gbs.mk
endif
