.PHONY: test test-sound test-cues

test: test-sound test-cues

test-sound:
	ruby -w lib/gb/tools/verify_sound_engine_flags.rb

test-cues:
	$(MAKE) -C games/d-pad-hero/xm2cues test
