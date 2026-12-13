# Santa's Hot Sauce Run, an animation for the Atari 8-bit:
# ca65/ld65 (cc65) -> .xex and a bootable .atr disk, run in atari800.
#
#   make        build build/santa.xex and build/santa.atr
#   make run    play the .xex in the emulator
#   make boot   boot the .atr in the emulator, as a real Atari would
#   make video  record one loop, with sound, to video/santa.mp4
#               (needs ffmpeg and atari800-rec: see tools/make_video.py)
EMU      ?= atari800
EMUFLAGS ?= -xl -xl-rev altirra -basic-rev altirra -nobasic -ntsc
PYTHON   ?= python3
# The logo converter needs Pillow; uv fetches it on demand.
PILLOW_PYTHON ?= uv run --quiet --with pillow python3

all: build/santa.xex build/santa.atr

build/santa.xex: src/santa.s src/atari.cfg build/barbaro.gr15
	@mkdir -p build
	cl65 -t atari -C src/atari.cfg --bin-include-dir build -l build/santa.lst -o $@ $<
	@rm -f src/santa.o

# The closing card's logo: PNG -> a strip of four-colour Atari graphics.
# (src/barbaro-mojo.png is the wordmark from src/barbaro-mojo.svg.)
build/barbaro.gr15: src/barbaro-mojo.png tools/logo2gr15.py
	@mkdir -p build
	$(PILLOW_PYTHON) tools/logo2gr15.py $< $@ build/barbaro-preview.png

# Bootable disk: boot loader + the .xex.
build/xexboot.bin: src/xexboot.s
	@mkdir -p build
	cl65 -t none --start-addr 0x0700 -o $@ $<
	@rm -f src/xexboot.o

build/santa.atr: build/santa.xex build/xexboot.bin tools/xex2atr.py
	$(PYTHON) tools/xex2atr.py build/xexboot.bin $< $@

run: build/santa.xex
	$(EMU) $(EMUFLAGS) -run $<

boot: build/santa.atr
	$(EMU) $(EMUFLAGS) $<

video: build/santa.xex
	@mkdir -p video
	$(PYTHON) tools/make_video.py $< video/santa.mp4

clean:
	rm -rf build

.PHONY: all run boot video clean
