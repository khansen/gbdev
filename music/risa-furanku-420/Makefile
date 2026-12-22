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

RUBY ?= ruby
XM2GB ?= xm2gb
WLA_SONG := $(SHARED_GB_LIB)/tools/generate_wla_song.rb
song.inc: $(SONG_XM) instruments.txt $(wildcard $(WLA_SONG))
	$(RUBY) $(WLA_SONG) "$(XM2GB)" $< instruments.txt $@

.PHONY: clean

clean:
	rm -f $(ROM_DELAY_FILES) $(PROGRAM).gbs $(PROGRAM).o $(PROGRAM).gb $(PROGRAM).sym

ifneq ($(filter gbs,$(MAKECMDGOALS)),)
include $(SHARED_GB_LIB)/gbs.mk
endif

ROM_START_OBJ := $(PROGRAM).o
include $(SHARED_GB_LIB)/rom-start.mk
