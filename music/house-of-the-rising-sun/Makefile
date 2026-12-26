.DELETE_ON_ERROR:

PROGRAM = HouseOfTheRisingSun
SONG_XM := house.xm
GBS_TITLE := House of the Rising Sun
SHARED_GB_LIB := ../../lib/gb
GBS_INPUTS := $(SONG_XM) rgbasm --xm-speed

$(PROGRAM).gb: $(PROGRAM).o sound-engine.o
	rgblink -t -n $(PROGRAM).sym -m $(PROGRAM).map -o $@ $(filter %.o,$^)
	rgbfix -v -p 0xFF $@
	$(ROM_DELAY_STAMP)

include $(SHARED_GB_LIB)/player.mk
include $(SHARED_GB_LIB)/song.mk
include $(SHARED_GB_LIB)/gbs.mk
include $(SHARED_GB_LIB)/rom-start.mk
