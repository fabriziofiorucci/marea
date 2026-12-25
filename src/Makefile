# MAREA for the Commodore 16.  Needs 64tass and python3.
TAP = ../dist/marea.tap
all: $(TAP)
build/assets.inc: tools/assets.py
	mkdir -p build && python3 tools/assets.py $@
build/marea.bin: marea.asm build/assets.inc
	64tass -q -Wall -b -o $@ -L build/marea.lst -l build/marea.lbl marea.asm
build/marea.lz: build/marea.bin tools/pack.py
	python3 tools/pack.py build/marea.bin $@
build/marea.prg: boot.asm build/marea.lz
	64tass -q -Wall -o $@ boot.asm
$(TAP): build/marea.prg tools/mktap.py
	mkdir -p ../dist && python3 tools/mktap.py build/marea.prg $@ MAREA
clean:
	rm -rf build
.PHONY: all clean
