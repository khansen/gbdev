# Each player uses its own WLA-DX song format.
ifeq ($(suffix $(OUT)),.sms)
XM2GB ?= xm2gb-wla-dx-nextgen
SONG_CHANNELS := --channels=0,1,2,3,4,5,6,7,8,9,10,11,12
PATTERN_TABLE := ^song_chn[0-9]+_pattern_table:
else
XM2GB ?= xm2gb-wla-dx
PATTERN_TABLE := ^song_pattern_table:
endif

song.inc: song.xm instruments.txt
	@set -e; tmp=$$(mktemp "$@.XXXXXX"); \
	trap 'rm -f "$$tmp"' EXIT; \
	"$(XM2GB)" $(SONG_CHANNELS) --instruments-map=instruments.txt "$<" > "$$tmp"; \
	if ! grep -q '^; Generated from song\.xm by xm2gb ' "$$tmp" || \
	   ! grep -Eq '$(PATTERN_TABLE)' "$$tmp" || ! grep -q '^\.db ' "$$tmp"; then \
	    echo "Wrong xm2gb output format for $(OUT)" >&2; exit 1; \
	fi; \
	chmod 644 "$$tmp"; mv "$$tmp" "$@"
