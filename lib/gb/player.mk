# Standalone playback for arrangements that use the XM's original speed.
PLAYER_UI := $(addprefix $(SHARED_GB_LIB)/ui/,font.inc font.bin ball.bin udlr.bin mute.bin)
PLAYER_HEADERS := $(SHARED_GB_LIB)/hardware.inc $(SHARED_GB_LIB)/sound-engine.inc

$(PROGRAM).o: main.s song.s song.inc $(SHARED_GB_LIB)/player.inc $(PLAYER_HEADERS) $(PLAYER_UI)
	rgbasm -I $(SHARED_GB_LIB)/ -o $@ main.s

sound-engine.o: $(SHARED_GB_LIB)/sound-engine.s $(PLAYER_HEADERS) $(SHARED_GB_LIB)/player.mk
	rgbasm -D SOUND_ENGINE_MUTE_ROUTING $(ROM_DELAY_FLAG) -I $(SHARED_GB_LIB)/ -o $@ $<
	$(ROM_DELAY_STAMP)

.PHONY: clean
clean:
	rm -f $(ROM_DELAY_FILES) $(PROGRAM).gbs $(PROGRAM).o sound-engine.o $(PROGRAM).sym $(PROGRAM).map $(PROGRAM).gb
