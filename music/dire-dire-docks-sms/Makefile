CC = wla-z80
CFLAGS = -o
LD = wlalink
LDFLAGS = -S

CHRS = ball.bin flag.bin font.bin scenery.bin fish.bin blooper.bin
OFILES = main.o
OUT = DireDireDocks.sms

$(OUT): $(OFILES) Makefile linkfile
	$(LD) $(LDFLAGS) linkfile $(OUT)

main.o: main.s $(CHRS) song.s song.inc
	$(CC) $(CFLAGS) $@ $<

include ../../lib/z80/song.mk

.PHONY: clean

clean:
	rm -f $(OFILES) *~ *.sym $(OUT)
