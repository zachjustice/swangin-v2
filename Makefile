GODOT ?= godot
BLENDER ?= blender
PYTHON ?= python3
RESOLUTION ?= 1920x1080
TOOL_HOME = $(CURDIR)/build/home
HEADLESS = HOME="$(TOOL_HOME)" "$(GODOT)" --headless --path game --log-file "$(CURDIR)/build/godot.log"
GENERATE = HOME="$(TOOL_HOME)" BLENDER_USER_RESOURCES="$(TOOL_HOME)/blender" "$(BLENDER)" --background --factory-startup --python-exit-code 1 --python
CAPTURE = "$(GODOT)" --path game --no-focus --disable-vsync --fixed-fps 60
# Covered windows may skip presentation. Studio scripts draw each view explicitly.
REVIEW = $(CAPTURE) --disable-render-loop

.PHONY: run editor import check bundle benchmark profile record stills playtest motion-record rally interface review sheets assets explorers turntables soundtrack

run: import
	"$(GODOT)" --path game

editor:
	"$(GODOT)" --path game --editor

build/home:
	mkdir -p "$@"

import: | build/home
	$(HEADLESS) --import

check: import
	GODOT="$(GODOT)" tools/check.sh

bundle: check
	GODOT="$(GODOT)" tools/bundle.sh

# These run with the real clock. Capture targets use a fixed step instead.
benchmark: import
	"$(GODOT)" --path game --resolution $(RESOLUTION) --disable-vsync -- --profile-arena $(ARGS)

profile: import
	"$(GODOT)" --path game --resolution $(RESOLUTION) -- --profile-arena $(ARGS)

record: import
	mkdir -p build/gauntlet
	$(CAPTURE) --write-movie "$(CURDIR)/build/gauntlet/bout.avi" --script ../tests/replay.gd -- --demo

stills: import
	$(CAPTURE) --resolution $(RESOLUTION) --script ../tests/replay.gd -- --demo

# Use the same inputs and checks for headless runs and recorded play.
playtest: import
	mkdir -p build/motion
	$(HEADLESS) --fixed-fps 60 --script ../tests/motion_poses.gd -- --no-save --csv="$(CURDIR)/build/motion/run.csv" $(ARGS)

motion-record: import
	mkdir -p build/motion
	$(CAPTURE) --resolution $(RESOLUTION) --write-movie "$(CURDIR)/build/motion/take.avi" --script ../tests/motion_poses.gd -- --no-save --csv="$(CURDIR)/build/motion/take.csv" $(ARGS)

rally: import
	mkdir -p build/motion
	$(CAPTURE) --resolution $(RESOLUTION) --write-movie "$(CURDIR)/build/motion/rally.avi" --script ../tests/rally.gd -- --no-save

interface: import
	$(CAPTURE) --resolution 1280x720 --script ../tests/interface.gd

review: import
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
	$(REVIEW) --resolution 1920x1080 --script ../tests/explorer_review.gd -- --publish
	$(MAKE) sheets

sheets: | build/home
	$(HEADLESS) --script ../tests/forest_sheets.gd
	$(HEADLESS) --script ../tests/album.gd

# The generators overwrite the corresponding Blender sources and exported models.
assets: | build/home
	$(GENERATE) blender/iron.py
	$(GENERATE) blender/ridge.py
	$(GENERATE) blender/raptor.py
	$(GENERATE) blender/outpost.py
	$(GENERATE) blender/lookouts.py
	$(MAKE) explorers

explorers: | build/home
	$(GENERATE) blender/explorer.py
	$(GENERATE) blender/explorer.py -- --panda
	$(GENERATE) blender/explorer.py -- --hunter
	$(GENERATE) blender/explorer.py -- --scout
	$(GENERATE) blender/explorer.py -- --iris

turntables: | build/home
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --publish
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --publish --panda
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --publish --hunter
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --publish --scout
	$(GENERATE) blender/explorer.py -- --preview --render --turntable --publish --iris

soundtrack:
	"$(PYTHON)" tools/soundtrack.py
