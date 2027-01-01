import csv
import json
import os
import shutil
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from tools import evidence, motion


class CaptureTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        tools = self.root/"tools"
        shutil.copytree(evidence.ROOT/"tools/vendor", tools/"vendor")
        for script in ("motion.py", "evidence.py", "evidence.html"):
            shutil.copy(evidence.ROOT/"tools"/script, tools)
        (self.root/"tests").mkdir()
        (self.root/"tests/motion_lab.gd").write_text('const LENGTH := {"stride":4,"held":5}')

    def capture(self, label, mode="asserted", start=3, fov=60):
        folder = self.root/evidence.RUNS/label
        folder.mkdir(parents=True)
        movie = folder/"take.mp4"
        movie.write_bytes(b"movie")
        trace = folder/"take.csv"
        fields = ["drill", "tick", "frame", *motion.FIELDS]
        fields += [bone+"_"+axis for bone in motion.BONES for axis in "xyz"]
        with trace.open("w", newline="") as stream:
            writer = csv.DictWriter(stream, fields, restval="0")
            writer.writeheader()
            for i in range(4):
                writer.writerow(dict(drill="stride", tick=i, frame=i+4, fov=fov))
        recipe = dict(version=1, mode=mode, inputs={}, engine="4.8", scene="main", seed=47,
                      bot_seed=16, rig={}, displays={})
        data = dict(name=label, drill="stride", size="640x480", side=False, recipe=recipe,
                    result="1 differences" if mode == "observed" else "0 differences",
                    clips={"stride": dict(start=start, ticks=4)},
                    files={p.name: evidence.digest(p) for p in (trace, movie)})
        (folder/"summary.json").write_text(json.dumps(data))
        return folder

    def cli(self, *args, code=0):
        result = subprocess.run([sys.executable, "-B", self.root/"tools/evidence.py", *args],
                                env=dict(os.environ, CODEX_HOME=str(self.root), ANIMATION_SKILL=str(self.root)),
                                text=True, capture_output=True)
        self.assertEqual(result.returncode, code, result.stdout+result.stderr)
        return result.stdout+result.stderr

    def test_stale_offset_preserves_viewer_and_blocks_frame_extraction(self):
        folder = self.capture("new")
        self.capture("stale", start=4)
        self.cli("report", "new")
        viewer = (folder/"index.html").read_bytes()
        self.assertIn("stride", self.cli("report", "new", "--before", "stale", code=1))
        self.assertEqual((folder/"index.html").read_bytes(), viewer)
        self.assertIn("stride", self.cli("frames", "stale", "stride", "0", code=1))

    def test_observations_can_only_be_the_baseline(self):
        self.capture("observed", mode="observed")
        self.capture("checked")
        self.cli("scan", "observed", "checked", "--out", "good.json")
        self.assertIn("observed", self.cli("scan", "checked", "observed", "--out", "bad.json", code=1))
        self.assertFalse((self.root/"bad.json").exists())

    def test_reject_observed_candidate_before_capture(self):
        self.capture("base")
        for action in ("trace", "record"):
            with self.subTest(action=action):
                self.cli(action, "candidate", "--before", "base", "--observe", code=2)
                self.assertFalse((self.root/evidence.RUNS/"candidate").exists())

    def test_comparison_without_installed_skills(self):
        def frames(movie, target, start, length):
            target.mkdir()
            for i in range(length):
                (target/f"{i:04}.jpg").write_bytes(b"frame")

        for label, fov in [("old", 60), ("new", 65)]:
            folder = self.capture(label, fov=fov)
            trace = folder/"take.csv"
            data = dict(name=label, drill="stride", clips=evidence.drills(trace), size="640x480", side=False)
            (folder/"summary.json").write_text(json.dumps(data))
            with patch.object(motion, "frames", frames):
                motion.extract(trace, data["clips"]["stride"], "stride", motion.recording(trace, data, "stride"))

        scan = ["scan", "old", "new", "--out", "scan.json"]
        packet = ["--drill", "stride", "--take", "Before", "old", "--take", "After", "new", "--no-sheets"]
        self.assertIn("held", self.cli(*scan, "--require", "held", code=1))
        self.assertIn("fov", self.cli(*scan, code=1))
        self.assertIn("fov", self.cli(*scan, "--allow", "grip", code=1))
        self.assertIn("fov", self.cli("packet", "strict", *packet, code=1))
        self.assertIn("allowed difference", self.cli(*scan, "--allow", "fov"))
        self.cli("packet", "study", *packet, "--allow", "fov")
        self.cli("brief", "study", "--refresh", "--no-sheets")
        brief = self.cli("brief", "study")
        self.assertIn("old (legacy)", brief)
        self.assertIn("Allowed changes: fov", brief)
        self.assertIn("allowed difference at tick 0", brief)


class WorkflowTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def test_generation_order_and_local_previews(self):
        def plan(target):
            return subprocess.check_output(["make", "-n", target], cwd=evidence.ROOT, text=True)
        for target in ("assets", "explorers"):
            commands = plan(target)
            self.assertLess(commands.rindex("blender/explorer.py"), commands.index("tools/surface_maps.gd"))
            self.assertEqual(commands.count("tools/surface_maps.gd"), 1)
        self.assertNotIn("explorer.py", plan("lighting"))
        self.assertNotIn("sky.py", plan("explorers"))
        for target in ("review", "character", "turntables"):
            self.assertNotIn("--publish", plan(target))

    def test_drill_names_come_from_the_viewer(self):
        result = subprocess.check_output([sys.executable, "-B", evidence.ROOT/"tools/evidence.py", "drills"], text=True)
        self.assertEqual(len(result.splitlines()), len(evidence.lengths()))
        self.assertRegex(result, r"single +105 +Standing jump")

    def test_reject_false_success(self):
        for line in ["window closed", "Explorer passed\nSCRIPT ERROR: failed"]:
            with self.assertRaisesRegex(ValueError, "render.log"):
                evidence.run(self.root/"render.log", [sys.executable, "-c", f"print({line!r})"], "Explorer passed")

    def test_requested_coverage_even_when_both_are_short(self):
        sizes = evidence.lengths()
        self.assertEqual(sizes["footwork"], 150)
        self.assertIn("drift", sizes)
        meta = dict(name="old", clips={"footwork": {"ticks": 150}})
        motion.coverage(meta, {"footwork": 150})
        with self.assertRaisesRegex(ValueError, "drift"):
            motion.coverage(meta, sizes)
        with self.assertRaisesRegex(ValueError, "footwork"):
            motion.coverage(meta, {"footwork": 151})

    def test_recipe_compatibility(self):
        recipe = dict(inputs={}, engine="4.8", scene="main", seed=47, bot_seed=16, rig={},
                      displays={"stride": {"view": "side", "scale": .8}})
        baseline = dict(name="base", recipe=recipe)
        for key in ("engine", "displays", "inputs", "seed", "scene", "bot_seed"):
            with self.assertRaisesRegex(ValueError, key):
                evidence.compatible(baseline, dict(name="other", recipe=dict(recipe, **{key: None})))
        other = dict(name="new", recipe=dict(recipe, displays={"stride": {"view": "side", "scale": .8, "fov": 55}}))
        evidence.compatible(baseline, other, ["fov"])
        other["recipe"]["displays"]["stride"]["scale"] = .5
        with self.assertRaisesRegex(ValueError, "displays"):
            evidence.compatible(baseline, other, ["fov"])

    def test_original_and_derived_evidence_integrity(self):
        trace = self.root/"take.csv"
        trace.write_text("drill,tick,frame,eye_x,eye_y,eye_z\nstride,0,4,0,0,0\nstride,1,5,0,0,0\n")
        movie = self.root/"take.mp4"
        movie.write_bytes(b"movie")
        clip = dict(start=3, ticks=2)
        data = dict(name=self.root.name, size="1080x720", clips={"stride": clip}, recipe={"version": 1},
                    files={trace.name: evidence.digest(trace), movie.name: evidence.digest(movie)})
        (self.root/"summary.json").write_text(json.dumps(data))
        rows = motion.recording(trace, evidence.summary(self.root), "stride")
        with patch.object(motion, "frames") as extract, patch.object(motion, "traces") as tables:
            def write(folder, rows):
                (folder/"motion.csv").write_text("motion")
                (folder/"joints.csv").write_text("joints")
            tables.side_effect = write
            cache = motion.extract(trace, clip, "stride", rows)
            self.assertEqual(motion.extract(trace, clip, "stride", rows), cache)
            extract.assert_called_once()
            (cache/"joints.csv").write_text("substitution")
            with self.assertRaisesRegex(ValueError, "Changed cache"):
                motion.extract(trace, clip, "stride", rows)
        trace.write_text("changed")
        with self.assertRaisesRegex(ValueError, "Changed evidence"):
            evidence.summary(self.root)

    def test_publish_only_verified_gallery(self):
        source = self.root/"study"
        gallery = source/"gallery"
        gallery.mkdir(parents=True)
        image = gallery/"explorer-cast.jpg"
        image.write_bytes(b"approved")
        data = dict(name="study", gallery={image.name: evidence.digest(image)})
        (source/"summary.json").write_text(json.dumps(data))
        with patch.object(evidence, "GALLERY", self.root/"docs"):
            with patch("builtins.print"):
                evidence.publish(source)
            image.write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "changed gallery"):
                evidence.publish(source)
            self.assertEqual((evidence.GALLERY/image.name).read_bytes(), b"approved")
