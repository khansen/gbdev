INSTALL = install
CFLAGS = -std=c11 -Wall -Wextra -Wpedantic -Wconversion -g
LFLAGS =
OBJS = xm2cues.o xm.o main.o

prefix = /usr/local
datarootdir = $(prefix)/share
datadir = $(datarootdir)
exec_prefix = $(prefix)
bindir = $(exec_prefix)/bin
infodir = $(datarootdir)/info
mandir = $(datarootdir)/man
docbookxsldir = /sw/share/xml/xsl/docbook-xsl

xm2cues: $(OBJS)
	$(CC) $(LFLAGS) $(OBJS) -o xm2cues

$(OBJS): xm.h
main.o xm2cues.o: xm2cues.h

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

test: xm2cues
	python3 test_xm2cues.py

install: xm2cues
	$(INSTALL) -m 0755 xm2cues $(bindir)

clean:
	rm -f $(OBJS) xm2cues xm2cues.exe

.PHONY: test clean install
