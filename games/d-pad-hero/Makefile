.DELETE_ON_ERROR:

PROGRAM = DPadHero
MAPLE := ../../music/maple-leaf-rag
HOUSE := ../../music/house-of-the-rising-sun

$(PROGRAM).gb: $(PROGRAM).o
	rgblink -t -n $(PROGRAM).sym -m $(PROGRAM).map -o $(PROGRAM).gb $(PROGRAM).o
	rgbfix -v -p 0xFF $(PROGRAM).gb

CHRS = targetsprites.bin \
	explosionsprites.bin \
	gamescreentiles.bin \
	gamescreentilemap.bin \
	playtestsettingsfont.bin \
	progressbartiles.bin \
	hitzonetiles.bin \
	hilitehitzonetiles.bin \
	misstiles.bin \
	healthbartiles.bin \
	facetiles.bin

$(PROGRAM).o: main.s \
	whiskeysong.s \
	whiskeysong.inc \
	whiskeycues.inc \
	$(MAPLE)/song.s \
	$(MAPLE)/song.inc \
	maplecues.inc \
	$(HOUSE)/song.s \
	$(HOUSE)/song.inc \
	housecues.inc \
	silentsong.s \
	silentsong.inc \
	hardware.inc \
	$(CHRS)
	rgbasm -o $(PROGRAM).o main.s

whiskeysong.inc: whiskey.xm whiskey-instruments.txt
	xm2gb --instruments-map=whiskey-instruments.txt $< > $@

$(MAPLE)/song.inc: $(MAPLE)/maple.xm $(MAPLE)/instruments.txt
	$(MAKE) -C $(MAPLE) song.inc

$(HOUSE)/song.inc: $(HOUSE)/house.xm $(HOUSE)/instruments.txt
	$(MAKE) -C $(HOUSE) song.inc

xm2cues/xm2cues: $(wildcard xm2cues/*.c xm2cues/*.h)
	$(MAKE) -C xm2cues

whiskeycues.inc: whiskey.xm
maplecues.inc: $(MAPLE)/maple.xm
housecues.inc: $(HOUSE)/house.xm
whiskeycues.inc maplecues.inc housecues.inc: xm2cues/xm2cues
	cd "$(dir $(filter %.xm,$^))" && "$(CURDIR)/xm2cues/xm2cues" "$(notdir $(filter %.xm,$^))" > "$(CURDIR)/$@"

silentsong.inc: silent.xm whiskey-instruments.txt
	xm2gb --instruments-map=whiskey-instruments.txt $< > $@

gamescreentiles.bin gamescreen.nam: gamescreen.chr
	packchr --character-output=gamescreentiles.bin --nametable-output=gamescreen.nam gamescreen.chr

gamescreentilemap.bin: gamescreen.nam
	packnam --width=20 --vram-address=0x9800 --output=gamescreentilemap.bin gamescreen.nam

.PHONY: clean

clean:
	rm $(PROGRAM).o $(PROGRAM).sym $(PROGRAM).map $(PROGRAM).gb
