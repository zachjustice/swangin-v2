GODOT ?= godot
BLENDER ?= blender
PYTHON ?= python3
RESOLUTION ?= 1920x1080
MOTION_DIR ?= build/motion
TOOL_HOME = $(CURDIR)/build/home
HEADLESS = HOME="$(TOOL_HOME)" "$(GODOT)" --headless --path game --log-file "$(CURDIR)/build/godot.log"
GENERATE = HOME="$(TOOL_HOME)" BLENDER_USER_RESOURCES="$(TOOL_HOME)/blender" "$(BLENDER)" --background --factory-startup --python-exit-code 1 --python
CAPTURE = "$(GODOT)" --path game --no-focus --disable-vsync --fixed-fps 60
REVIEW = $(CAPTURE) --disable-render-loop

.PHONY: run animations canyon violet violet-assets violet-replay editor import check bundle benchmark profile record stills playtest motion-record combat-record rally interface review character sheets assets lighting sky surfaces explorers turntables soundtrack armory combat-sounds

PLAY_ARGS = $(ARGS) $(if $(filter --debug-log,$(ARGS)),--debug-build=$(shell git describe --always --dirty --exclude '*' 2>/dev/null || echo unknown))

run: import
	"$(GODOT)" --path game $(if $(ARGS),-- $(PLAY_ARGS))

animations: import
	"$(GODOT)" --path game --script ../tools/animations.gd -- --no-save --raw-render

canyon: import
	"$(GODOT)" --path game -- --canyon --no-save

SUNREACH_SHEET = build/evidence/sunreach-model
SUNREACH_SVG = XDG_CACHE_HOME="$(TOOL_HOME)/.cache" HOME="$(TOOL_HOME)" rsvg-convert
SUNREACH_PASS = $(CAPTURE) --windowed --resolution 1280x720 --script ../tools/sunreach_pair.gd -- --sunreach --no-save --raw-render

.PHONY: sunreach sunreach-assets sunreach-silhouettes sunreach-sheet sunreach-plate sunreach-pair
sunreach: import
	"$(GODOT)" --path game -- --sunreach --no-save $(PLAY_ARGS)

sunreach-assets: | build/home
	$(GENERATE) blender/sunreach.py

sunreach-silhouettes: | build/home
	$(GENERATE) blender/sunreach_silhouettes.py -- $(ARGS)

sunreach-pair: import
	$(SUNREACH_PASS) $(ARGS)
	$(SUNREACH_PASS) --clay $(ARGS)

sunreach-sheet: | build/home
	$(GENERATE) blender/sunreach_sheet.py -- --out $(SUNREACH_SHEET) $(ARGS)
	$(MAKE) sunreach-plate

sunreach-plate: | build/home
	"$(PYTHON)" tools/sunreach_plate.py $(SUNREACH_SHEET)
	$(SUNREACH_SVG) -f pdf -o $(SUNREACH_SHEET)/Sunreach.pdf $(SUNREACH_SHEET)/Sunreach.svg
	$(SUNREACH_SVG) -d 254 -p 254 -o $(SUNREACH_SHEET)/Sunreach.png $(SUNREACH_SHEET)/Sunreach.svg
	$(SUNREACH_SVG) -w 1812 -o $(SUNREACH_SHEET)/preview.png $(SUNREACH_SHEET)/Sunreach.svg

violet: import
	"$(GODOT)" --path game -- --violet --no-save

editor:
	"$(GODOT)" --path game --editor

build/home:
	mkdir -p "$@"

import: | build/home
	@$(HEADLESS) --import > build/import.log 2>&1 || { tail -20 build/import.log; exit 1; }
	@if grep -Em 1 -A 6 'ERROR:|SCRIPT ERROR|Warning treated as error' build/import.log; then \
		echo "Import failed. See build/import.log"; exit 1; fi

.PHONY: clean clean-preview check-tools lint avoid
clean:
	@"$(PYTHON)" tools/clean.py

clean-preview:
	@"$(PYTHON)" tools/clean.py --preview

avoid:
	"$(PYTHON)" tools/avoid.py

lint: avoid
	"$(PYTHON)" tools/no_comments.py

check-tools: lint
	"$(PYTHON)" -B -m unittest discover -s tests

check: import check-tools
	GODOT="$(GODOT)" tools/check.sh

bundle: check
	GODOT="$(GODOT)" tools/bundle.sh

benchmark: import
	"$(GODOT)" --path game --resolution $(RESOLUTION) --disable-vsync -- --profile-arena $(ARGS)

profile: import
	"$(GODOT)" --path game --resolution $(RESOLUTION) -- --profile-arena $(ARGS)

record: import
	mkdir -p build/gauntlet
	$(CAPTURE) --write-movie "$(CURDIR)/build/gauntlet/bout.avi" --script ../tests/replay.gd -- --demo

stills: import
	$(CAPTURE) --resolution $(RESOLUTION) --script ../tests/replay.gd -- --demo

STAGE_MOTION = set -eu; mkdir -p "$(MOTION_DIR)"; \
	out=$$(cd "$(MOTION_DIR)" && pwd); \
	stage=$$(mktemp -d "$$out/.new.XXXXXX"); \
	trap 'rm -f "$$stage"/*; rmdir "$$stage"' EXIT; \
	publish() { \
		log=$$1; marker=$$2; shift 2; \
		if grep -Eq 'ERROR:|SCRIPT ERROR|Warning treated as error' "$$log" || ! grep -Eq "$$marker" "$$log"; then \
			echo "Incomplete playtest. Keeping the previous files." >&2; exit 1; \
		fi; \
		for file do \
			test -s "$$file"; \
			dest="$$out/$$(basename "$$file")"; \
			if [ -e "$$dest" ] && [ ! -f "$$dest" ]; then \
				echo "Cannot replace $$dest. Keeping the previous files." >&2; exit 1; \
			fi; \
		done; \
		mv "$$@" "$$out/"; \
		echo "Saved to $$out/"; \
	}
MOTION_SCRIPT = --script ../tests/motion_poses.gd -- --no-save

playtest: import
	@$(STAGE_MOTION); \
	$(HEADLESS) --fixed-fps 60 $(MOTION_SCRIPT) --csv="$$stage/run.csv" $(ARGS); \
	publish build/godot.log '^Motion (lab|observations) ' "$$stage/run.csv"

motion-record: import
	@$(STAGE_MOTION); \
	$(CAPTURE) --resolution $(RESOLUTION) --log-file "$$stage/run.log" --write-movie "$$stage/take.avi" \
		$(MOTION_SCRIPT) --csv="$$stage/take.csv" $(ARGS); \
	publish "$$stage/run.log" '^Motion (lab|observations) ' "$$stage/take.avi" "$$stage/take.csv"

rally: import
	@$(STAGE_MOTION); \
	$(CAPTURE) --resolution $(RESOLUTION) --log-file "$$stage/run.log" --write-movie "$$stage/rally.avi" \
		--script ../tests/rally.gd -- --no-save; \
	publish "$$stage/run.log" '^Rally  0 differences' "$$stage/rally.avi"

combat-record: import
	@$(STAGE_MOTION); \
	record_combat() { \
		take=$$1; script=$$2; shift 2; \
		$(CAPTURE) --resolution $(RESOLUTION) --log-file "$$stage/$$take.log" --write-movie "$$stage/$$take.avi" \
			--script "../tests/combat_$$script.gd" -- --no-save "$$@"; \
		publish "$$stage/$$take.log" '^Armed (crossings|transfer|encounters)  0 failures' "$$stage/$$take.log" "$$stage/$$take.avi"; \
	}; \
	record_combat crossing crossing; \
	record_combat side crossing --side; \
	record_combat turn crossing --violet --reversal; \
	record_combat return crossing --violet --reversal --side; \
	record_combat transfer crossing --transfer; \
	record_combat regrip crossing --transfer --side; \
	record_combat encounters encounters; \
	record_combat clean encounters --clean; \
	record_combat close encounters --close

violet-replay: import
	@$(STAGE_MOTION); \
	$(CAPTURE) --resolution $(RESOLUTION) --log-file "$$stage/run.log" --write-movie "$$stage/violet.avi" \
		--script ../tests/violet.gd -- --violet --no-save; \
	publish "$$stage/run.log" '^Violet Reach  .*  0 failures' "$$stage/violet.avi"

interface: RESOLUTION = 1280x720
interface: import
	$(CAPTURE) --resolution $(RESOLUTION) --script ../tests/interface.gd -- $(ARGS)

character: import
	$(REVIEW) --resolution $(RESOLUTION) --script ../tests/explorer_review.gd

review: import
	$(REVIEW) --resolution 854x480 --script ../tests/motion_blur.gd
	$(REVIEW) --resolution 640x640 --script ../tests/relic_review.gd
	$(REVIEW) --resolution 640x640 --script ../tests/relic_review.gd -- --outpost
	$(REVIEW) --resolution 640x640 --script ../tests/relic_review.gd -- --lookouts
	$(REVIEW) --resolution 640x640 --script ../tests/relic_review.gd -- --standards
	$(REVIEW) --resolution 640x640 --script ../tests/relic_review.gd -- --ridge
	$(REVIEW) --resolution 1000x564 --script ../tests/kite_review.gd
	$(REVIEW) --resolution 1280x720 --script ../tests/basin_review.gd
	$(REVIEW) --resolution 1280x720 --script ../tests/forest_review.gd -- --lineup
	$(REVIEW) --resolution 1280x720 --script ../tests/forest_review.gd -- --arena
	$(REVIEW) --resolution 1280x720 --script ../tests/forest_nursery.gd
	$(REVIEW) --resolution 1280x720 --script ../tests/scenery_review.gd
	$(REVIEW) --resolution 1920x1080 --script ../tests/explorer_review.gd
	$(MAKE) sheets

sheets: | build/home
	$(HEADLESS) --script ../tests/forest_sheets.gd
	$(HEADLESS) --script ../tests/album.gd

armory: | build/home
	$(GENERATE) blender/armory.py

combat-sounds:
	"$(PYTHON)" tools/combat_sounds.py

assets: sky violet-assets sunreach-assets armory | build/home
	$(GENERATE) blender/iron.py
	$(GENERATE) blender/ridge.py
	$(GENERATE) blender/raptor.py
	$(GENERATE) blender/outpost.py
	$(GENERATE) blender/lookouts.py
	$(MAKE) explorers

lighting: sky surfaces

sky: | build/home
	$(GENERATE) blender/sky.py

surfaces: | build/home
	$(HEADLESS) --script ../tools/surface_maps.gd

explorers: | build/home
	$(GENERATE) blender/explorer.py
	$(GENERATE) blender/explorer.py -- --panda
	$(GENERATE) blender/explorer.py -- --hunter
	$(GENERATE) blender/explorer.py -- --scout
	$(GENERATE) blender/explorer.py -- --iris
	$(MAKE) surfaces

turntables: | build/home
	$(GENERATE) blender/explorer.py -- --preview --render --turntable
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --panda
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --hunter
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --scout
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --iris

soundtrack:
	"$(PYTHON)" tools/soundtrack.py

violet-assets: | build/home
	$(GENERATE) blender/violet.py
