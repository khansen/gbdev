# Each player uses its own WLA-DX song format.
ifeq ($(suffix $(OUT)),.sms)
PLAYER_TOOL := xm2sms
SONG_CHANNELS := --channels=0,1,2,3,4,5,6,7,8,9,10,11,12
PATTERN_TABLE := ^song_chn[0-9]+_pattern_table:
else
PLAYER_TOOL := xm2gg
PATTERN_TABLE := ^song_pattern_table:
endif
XM_CONVERTER ?= $(PLAYER_TOOL)

song.inc: song.xm instruments.txt
	@set -e; tmp=$$(mktemp "$@.XXXXXX"); \
	trap 'rm -f "$$tmp"' EXIT; \
	"$(XM_CONVERTER)" $(SONG_CHANNELS) --instruments-map=instruments.txt "$<" > "$$tmp"; \
	if ! grep -q '^; Generated from song\.xm by $(PLAYER_TOOL) ' "$$tmp" || \
	   ! grep -Eq '$(PATTERN_TABLE)' "$$tmp" || ! grep -q '^\.db ' "$$tmp"; then \
	    echo "Expected $(PLAYER_TOOL) output for $(OUT)" >&2; exit 1; \
	fi; \
	chmod 644 "$$tmp"; mv "$$tmp" "$@"
