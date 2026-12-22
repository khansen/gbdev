# Standalone demos only. Neither GBS nor Mixcart uses the startup wait.
ROM_START_DELAY ?= 30
ROM_START_OBJ ?= sound-engine.o
ROM_DELAY_FILES := .$(ROM_START_OBJ).delay .$(PROGRAM).gb.delay

ifneq ($(if $(MAKECMDGOALS),$(filter-out clean gbs $(PROGRAM).gbs,$(MAKECMDGOALS)),default),)
delay := $(strip $(ROM_START_DELAY))
ifneq ($(words $(delay)),1)
$(error ROM_START_DELAY must be an integer from 0 to 255)
endif
ifeq ($(filter $(shell seq 0 255),$(delay)),)
$(error ROM_START_DELAY must be an unpadded decimal integer from 0 to 255)
endif
ifneq ($(delay),0)
ROM_DELAY_FLAG := -D ROM_START_DELAY=$(delay)
endif

# Remember both stages. A partial object rebuild can have the same mtime
# as the old linked ROM, especially on older versions of GNU Make.
ROM_DELAY_STAMP = @printf '%s\n' '$(delay)' > .$@.delay
.PHONY: force-rom-delay
ifneq ($(shell cat .$(ROM_START_OBJ).delay 2>/dev/null),$(delay))
$(ROM_START_OBJ) $(PROGRAM).gb: force-rom-delay
endif
ifneq ($(shell cat .$(PROGRAM).gb.delay 2>/dev/null),$(delay))
$(PROGRAM).gb: force-rom-delay
endif
endif
