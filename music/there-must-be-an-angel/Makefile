.DELETE_ON_ERROR:

PROGRAM = ThereMustBeAnAngel
SONG_XM := song.xm
GBS_TITLE := There Must Be an Angel
SHARED_GB_LIB := ../../lib/gb
SOUND_ENGINE_FLAGS ?= -D NO_SONG_SPEED_ADJUSTMENT

$(PROGRAM).gb: $(PROGRAM).o sound-engine.o
	rgblink -t -n $(PROGRAM).sym -m $(PROGRAM).map -o $(PROGRAM).gb $(PROGRAM).o sound-engine.o
	rgbfix -v -p 0xFF $(PROGRAM).gb
	$(ROM_DELAY_STAMP)

$(PROGRAM).o: main.s song.s song.inc hardware.inc font.bin flag.bin cloud.bin angel.bin bigheart.bin heart.bin $(SHARED_GB_LIB)/sound-engine.inc
	rgbasm -I $(SHARED_GB_LIB)/ -o $(PROGRAM).o main.s

sound-engine.o: $(SHARED_GB_LIB)/sound-engine.s $(SHARED_GB_LIB)/sound-engine.inc hardware.inc
	rgbasm $(SOUND_ENGINE_FLAGS) $(ROM_DELAY_FLAG) -I . -I $(SHARED_GB_LIB)/ -o $@ $(SHARED_GB_LIB)/sound-engine.s
	$(ROM_DELAY_STAMP)

song.inc: $(SONG_XM) instruments.txt
	xm2gb --instruments-map=instruments.txt $< > $@

.PHONY: clean

clean:
	rm -f $(ROM_DELAY_FILES) $(PROGRAM).gbs $(PROGRAM).o sound-engine.o $(PROGRAM).sym $(PROGRAM).map $(PROGRAM).gb

include $(SHARED_GB_LIB)/gbs.mk

include $(SHARED_GB_LIB)/rom-start.mk
