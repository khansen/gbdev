# Standalone song data. Only the WLA-GB ROMs override the assembly syntax.
XM2GB ?= xm2gb
RUBY ?= ruby

song.inc: $(SONG_XM) instruments.txt
	$(RUBY) $(SHARED_GB_LIB)/tools/check_xm2gb.rb "$(XM2GB)"
	"$(XM2GB)" $(SONG_ASM) $(SONG_CHANNELS) --instruments-map=instruments.txt --output="$@" "$<"
