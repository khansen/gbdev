.DELETE_ON_ERROR:

PROGRAM := Mixcart
BUILD_DIR := build
GENERATED_DIR := $(BUILD_DIR)/generated
VENV := $(BUILD_DIR)/venv
MANIFEST := songs.mk
SONGS_PER_PAGE ?= 12
EDITION_DATE ?= 2026-12-23
AUTO_GAP_FRAMES ?= 0
TRIM_QUIET_TAILS ?= 1
export EDITION_DATE AUTO_GAP_FRAMES TRIM_QUIET_TAILS
SHARED_ENGINE_DIR := ../../lib/gb
VERIFY_BUILD_DIR := $(BUILD_DIR)/verify-paging
VERIFY_ROM := $(VERIFY_BUILD_DIR)/$(PROGRAM).gb
VERIFY_SYM := $(VERIFY_BUILD_DIR)/$(PROGRAM).sym
VERIFY_GAP_DIR := $(BUILD_DIR)/verify-gap
VERIFY_AUTO_BUILD_DIR := $(BUILD_DIR)/verify-auto
VERIFY_AUTO_ROM := $(VERIFY_AUTO_BUILD_DIR)/$(PROGRAM).gb
VERIFY_AUTO_SYM := $(VERIFY_AUTO_BUILD_DIR)/$(PROGRAM).sym

RGBASM := rgbasm
RGBLINK := rgblink
RGBFIX := rgbfix
XM2GB := xm2gb
RUBY := ruby
RGBASM_INCLUDES := -I src/ -I $(SHARED_ENGINE_DIR)/
SOUND_ENGINE_FLAGS := \
	-D NO_SONG_SPEED_ADJUSTMENT \
	-D SOUND_ENGINE_ENABLE_PAUSE \
	-D SOUND_ENGINE_ENABLE_STOP \
	-D SOUND_ENGINE_ENABLE_SFX
SOUND_ENGINE_OBJS := \
	$(BUILD_DIR)/sound_engine.o \
	$(BUILD_DIR)/sfx.o
SOUND_ENGINE_S := $(SHARED_ENGINE_DIR)/sound-engine.s
SOUND_ENGINE_INC := $(SHARED_ENGINE_DIR)/sound-engine.inc

include $(MANIFEST)

quote = '$(subst ','"'"',$(1))'
ifdef SONG_DURATION_SECONDS_OVERRIDE
$(error Use SONG_DURATION_TICKS_OVERRIDE in playback ticks)
endif
ifneq ($(origin SONG_DURATION_TICKS_OVERRIDE),undefined)
DURATION_ARG := $(call quote,$(value SONG_DURATION_TICKS_OVERRIDE))
endif

# Validate before using any user-supplied name in a rule. Only the selected
# projects become prerequisites. GBS builds read the full manifest separately.
ROM_OPTION :=
ifeq ($(origin SONGS),command line)
ROM_OPTION := SONGS
endif
ifeq ($(origin PLAYLIST),command line)
ROM_OPTION += PLAYLIST
endif
ROM_OPTION := $(strip $(ROM_OPTION))
ifneq ($(word 2,$(ROM_OPTION)),)
$(error Specify either SONGS or PLAYLIST, not both)
endif
ifneq ($(ROM_OPTION),)
ifneq ($(filter gbs verify-gbs,$(MAKECMDGOALS)),)
ifeq ($(filter-out gbs verify-gbs clean verify-env FORCE,$(MAKECMDGOALS)),)
$(error Use GBS_SONGS for a custom GBS playlist)
endif
endif
ROM_SONGS := $(shell $(RUBY) tools/read_playlist.rb $(MANIFEST) $(ROM_OPTION) $(call quote,$(value $(ROM_OPTION))))
ifeq ($(ROM_SONGS),)
$(error Invalid ROM playlist)
endif
export MIXCART_ROM_SONGS := $(ROM_SONGS)
else
ROM_SONGS := $(SONGS)
unexport MIXCART_ROM_SONGS
endif

SONG_OBJS := $(foreach song,$(ROM_SONGS),$(GENERATED_DIR)/$(song).o)
SONG_INCS := $(foreach song,$(ROM_SONGS),$(GENERATED_DIR)/$(song).inc)
SONG_SOURCE_FILES := $(foreach song,$(ROM_SONGS),\
	$($(song)_SOURCE)/Makefile \
	$($(song)_SOURCE)/$($(song)_XM) \
	$($(song)_SOURCE)/$($(song)_INSTRUMENTS) \
	$($(song)_SOURCE)/$($(song)_SONG_ASM) \
	$($(song)_SOURCE)/$($(song)_MAIN_ASM))

OBJS := \
	$(BUILD_DIR)/main.o \
	$(SOUND_ENGINE_OBJS) \
	$(SONG_OBJS)

ROM := $(BUILD_DIR)/$(PROGRAM).gb
MAP := $(BUILD_DIR)/$(PROGRAM).map
SYM := $(BUILD_DIR)/$(PROGRAM).sym

# A playlist change can remove a prerequisite or replace catalog.inc within
# one make timestamp tick. Always assemble the catalog and relink the ROM.
# Keep the previous cartridge until the link and header fix both succeed.
$(ROM): $(GENERATED_DIR)/sources.ok $(OBJS) FORCE
	@set -e; \
	for dest in "$@" "$(SYM)" "$(MAP)"; do \
		if test -L "$$dest" || { test -e "$$dest" && ! test -f "$$dest"; }; then \
			echo "Expected a regular file at $$dest" >&2; exit 1; \
		fi; \
	done; \
	tmp=$$(mktemp -d "$(BUILD_DIR)/.link.XXXXXX"); \
	trap 'rm -f "$$tmp/rom" "$$tmp/map" "$$tmp/sym"; rmdir "$$tmp"' EXIT; \
	$(RGBLINK) -n "$$tmp/sym" -m "$$tmp/map" -o "$$tmp/rom" $(OBJS); \
	$(RGBFIX) -v -p 0xFF -m MBC5 -r 0 -t "MIXCART" "$$tmp/rom"; \
	mv "$$tmp/sym" $(SYM); mv "$$tmp/map" $(MAP); \
	cmp -s "$$tmp/rom" "$@" || mv "$$tmp/rom" "$@"

$(BUILD_DIR)/main.o: src/main.s $(SHARED_ENGINE_DIR)/hardware.inc $(SOUND_ENGINE_INC) \
		$(SHARED_ENGINE_DIR)/ui/font.inc $(SHARED_ENGINE_DIR)/ui/font.bin \
		$(SHARED_ENGINE_DIR)/ui/ball.bin $(SHARED_ENGINE_DIR)/ui/udlr.bin \
		$(SHARED_ENGINE_DIR)/ui/mute.bin src/ui/logo.bin \
		$(GENERATED_DIR)/catalog.inc FORCE
	mkdir -p $(BUILD_DIR)
	$(RGBASM) $(RGBASM_INCLUDES) -I $(GENERATED_DIR)/ -o $@ $<

$(BUILD_DIR)/sound_engine.o: $(SOUND_ENGINE_S) $(SOUND_ENGINE_INC) $(SHARED_ENGINE_DIR)/hardware.inc Makefile
	mkdir -p $(BUILD_DIR)
	$(RGBASM) $(RGBASM_INCLUDES) $(SOUND_ENGINE_FLAGS) -o $@ $<

$(BUILD_DIR)/sfx.o: src/sfx.s
	mkdir -p $(BUILD_DIR)
	$(RGBASM) $(RGBASM_INCLUDES) -o $@ $<

$(GENERATED_DIR)/%.o: $(GENERATED_DIR)/%.s $(GENERATED_DIR)/%.inc
	$(RGBASM) $(RGBASM_INCLUDES) -o $@ $<

define SONG_RULES
$(GENERATED_DIR)/$(1).s: $($(1)_SOURCE)/$($(1)_SONG_ASM) $($(1)_SOURCE)/$($(1)_MAIN_ASM) $(SHARED_ENGINE_DIR)/tools/generate_song_asm.rb Makefile $(GENERATED_DIR)/$(1).inc | $(GENERATED_DIR)/sources.ok
	mkdir -p $(GENERATED_DIR)
	$(RUBY) $(SHARED_ENGINE_DIR)/tools/generate_song_asm.rb $(1) $($(1)_PREFIX) auto \
		$($(1)_SOURCE)/$($(1)_SONG_ASM) \
		$($(1)_SOURCE)/$($(1)_MAIN_ASM) \
		$(GENERATED_DIR)/$(1).inc $$@ \
		$(or $($(1)_SOURCE_ASSEMBLER),rgbasm)

$(GENERATED_DIR)/$(1).inc: $($(1)_SOURCE)/$($(1)_XM) $($(1)_SOURCE)/$($(1)_INSTRUMENTS) Makefile $(MANIFEST) $(SHARED_ENGINE_DIR)/tools/use_xm_speed.rb | $(GENERATED_DIR)/sources.ok
	mkdir -p $(GENERATED_DIR)
	$(XM2GB) --label-prefix=$($(1)_PREFIX) --instruments-map=$($(1)_SOURCE)/$($(1)_INSTRUMENTS) $$< > $$@
ifeq ($($(1)_XM_SPEED),1)
	$(RUBY) $(SHARED_ENGINE_DIR)/tools/use_xm_speed.rb $$@ $($(1)_PREFIX)
endif
endef

$(foreach song,$(ROM_SONGS),$(eval $(call SONG_RULES,$(song))))

$(GENERATED_DIR)/sources.ok: $(MANIFEST) Makefile tools/verify_sources.rb tools/catalog_lib.rb $(SONG_SOURCE_FILES) FORCE
	mkdir -p $(GENERATED_DIR)
	$(RUBY) $(SHARED_ENGINE_DIR)/tools/check_xm2gb.rb $(XM2GB)
	$(RUBY) tools/verify_sources.rb $(MANIFEST) $@

$(GENERATED_DIR)/catalog.inc: $(MANIFEST) Makefile tools/generate_catalog_asm.rb \
		tools/catalog_lib.rb tools/analyze_durations.rb $(SHARED_ENGINE_DIR)/credits.json \
		$(SHARED_ENGINE_DIR)/tools/credits.rb $(SONG_INCS) FORCE
	mkdir -p $(GENERATED_DIR)
	$(RUBY) tools/generate_catalog_asm.rb $(MANIFEST) $(SONGS_PER_PAGE) $@ $(DURATION_ARG)

.PHONY: all clean duration-report size-report verify verify-credits verify-durations verify-diff verify-env FORCE

FORCE:

all: $(ROM)

size-report: $(ROM)
	$(RUBY) tools/report_sizes.rb $(MAP)

duration-report: $(SONG_INCS)
	$(RUBY) tools/analyze_durations.rb $(MANIFEST) $(GENERATED_DIR)

verify-env:
	@test -d $(VENV) || python3 -m venv $(VENV)
	@$(VENV)/bin/python -c "import pyboy, numpy" 2>/dev/null || $(VENV)/bin/pip install -q pyboy numpy

# Use the same validated selection for every fixture even if the file
# changes while the first ROM is running. The child still validates SONGS.
VERIFY_PLAYLIST := $(if $(filter PLAYLIST,$(ROM_OPTION)),ROM_OPTION=SONGS SONGS="$(ROM_SONGS)")
verify-credits: $(ROM) verify-env
	@$(VENV)/bin/python tools/verify_credits.py $(ROM) $(foreach song,$(ROM_SONGS),$(call quote,$($(song)_SOURCE)))

verify: $(ROM) verify-env verify-credits
	@$(VENV)/bin/python tools/verify_playback.py $(ROM) --sym $(SYM)
	@$(MAKE) $(VERIFY_PLAYLIST) BUILD_DIR=$(VERIFY_BUILD_DIR) SONGS_PER_PAGE=1 $(VERIFY_ROM)
	@$(VENV)/bin/python tools/verify_playback.py $(VERIFY_ROM) --sym $(VERIFY_SYM) \
		--expect-songs-per-page=1 --require-page-turn
	@$(MAKE) $(VERIFY_PLAYLIST) BUILD_DIR=$(VERIFY_AUTO_BUILD_DIR) AUTO_GAP_FRAMES=0 SONG_DURATION_TICKS_OVERRIDE=61 \
		$(VERIFY_AUTO_ROM)
	@$(VENV)/bin/python tools/verify_playback.py $(VERIFY_AUTO_ROM) \
		--sym $(VERIFY_AUTO_SYM) --require-auto-advance
	@$(MAKE) $(VERIFY_PLAYLIST) BUILD_DIR=$(VERIFY_GAP_DIR) AUTO_GAP_FRAMES=30 $(VERIFY_GAP_DIR)/$(PROGRAM).gb
	@$(VENV)/bin/python tools/verify_gaps.py $(VERIFY_GAP_DIR)/$(PROGRAM).gb 30

verify-durations: $(ROM) verify-env
	@$(VENV)/bin/python tools/verify_durations.py $(ROM)

verify-diff: $(ROM) verify-env tools/verify_diff.rb
	@$(RUBY) tools/verify_diff.rb $(MANIFEST) $(ROM) $(SYM) $(VENV)/bin/python

clean:
	rm -rf $(BUILD_DIR)

GBS_OUTPUT := $(BUILD_DIR)/$(PROGRAM).gbs
GBS_TITLE := Mixcart
GBS_BUILDER := tools/build_album.rb
GBS_INPUTS := $(MANIFEST)
include $(SHARED_ENGINE_DIR)/gbs.mk

.PHONY: verify-gbs
verify-gbs: gbs
	$(RUBY) $(GBS_BUILDER) --verify "$(GBS_OUTPUT)" $(MANIFEST)
