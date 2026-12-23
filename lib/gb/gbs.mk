# Include after the normal ROM target. Keep all GBS intermediates private,
# including the regenerated song data for older WLA-GB projects.
GBS_COPYRIGHT ?=
GBS_ASSEMBLER ?= rgbasm
GBS_OUTPUT ?= $(PROGRAM).gbs
GBS_BUILDER ?= $(SHARED_GB_LIB)/tools/build_gbs.rb
GBS_INPUTS ?= $(SONG_XM) $(GBS_ASSEMBLER)
XM2GB ?= xm2gb
RGBASM ?= rgbasm
RGBLINK ?= rgblink
RUBY ?= ruby

.PHONY: gbs
gbs: export GBS_TITLE := $(GBS_TITLE)
ifneq ($(origin GBS_ARTIST),undefined)
gbs: export GBS_ARTIST := $(GBS_ARTIST)
endif
gbs: export GBS_COPYRIGHT := $(GBS_COPYRIGHT)
gbs: export XM2GB := $(XM2GB)
gbs: export RGBASM := $(RGBASM)
gbs: export RGBLINK := $(RGBLINK)
gbs:
	$(RUBY) "$(GBS_BUILDER)" "$(GBS_OUTPUT)" $(GBS_INPUTS)
