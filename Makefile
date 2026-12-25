PYTHON ?= python3
ZIG ?= zig
export ZIG GAME GAME_US
ifdef PSPDEV
export PATH := $(PSPDEV)/bin:$(PATH)
endif

.PHONY: all test verify clean

all:
	$(PYTHON) -B tools/build.py

test: all
	$(PYTHON) -B -m unittest discover -s tests -v

verify: test
	$(PYTHON) -B tools/build.py --verify

clean:
	$(PYTHON) -B -c "import shutil, pathlib; p = pathlib.Path('build'); p.is_dir() and shutil.rmtree(p)"
