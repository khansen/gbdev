# Include after the normal ROM target. Keep all GBS intermediates private,
# including the regenerated song data for older WLA-GB projects.
GBS_ARTIST ?= Kent Hansen
GBS_COPYRIGHT ?=
GBS_ASSEMBLER ?= rgbasm
XM2GB ?= xm2gb
RGBASM ?= rgbasm
RGBLINK ?= rgblink
RUBY ?= ruby

.PHONY: gbs
gbs: export GBS_TITLE := $(GBS_TITLE)
gbs: export GBS_ARTIST := $(GBS_ARTIST)
gbs: export GBS_COPYRIGHT := $(GBS_COPYRIGHT)
gbs: export XM2GB := $(XM2GB)
gbs: export RGBASM := $(RGBASM)
gbs: export RGBLINK := $(RGBLINK)
gbs:
	$(RUBY) $(SHARED_GB_LIB)/tools/build_gbs.rb $(PROGRAM).gbs $(SONG_XM) $(GBS_ASSEMBLER)
