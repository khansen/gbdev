.DELETE_ON_ERROR:

PROGRAM = MapleLeafRag
SONG_XM := maple.xm
GBS_TITLE := Maple Leaf Rag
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
