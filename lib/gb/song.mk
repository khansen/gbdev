# Standalone RGBDS song data.
XM2GB ?= xm2gb
RUBY ?= ruby

song.inc: $(SONG_XM) instruments.txt
	$(RUBY) $(SHARED_GB_LIB)/tools/check_xm2gb.rb "$(XM2GB)"
	@set -e; tmp=$$(mktemp "$@.XXXXXX"); \
	trap 'rm -f "$$tmp"' EXIT; \
	"$(XM2GB)" $(SONG_CHANNELS) --instruments-map=instruments.txt "$<" > "$$tmp"; \
	chmod 644 "$$tmp"; mv "$$tmp" "$@"
