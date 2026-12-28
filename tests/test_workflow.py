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
        self.assertRegex(result, r"stride +120 +Running jump")

    def test_reject_false_success(self):
        for line in ["window closed", "Explorer passed\nSCRIPT ERROR: failed"]:
            with self.assertRaisesRegex(ValueError, "render.log"):
                evidence.run(self.root/"render.log", [sys.executable, "-c", f"print({line!r})"], "Explorer passed")

    def test_requested_coverage_even_when_both_are_short(self):
        sizes = evidence.lengths()
        self.assertEqual(sizes["stride"], 120)
        self.assertIn("drift", sizes)
        meta = dict(name="old", clips={"stride": {"ticks": 120}})
        motion.coverage(meta, {"stride": 120})
        with self.assertRaisesRegex(ValueError, "drift"):
            motion.coverage(meta, sizes)
        with self.assertRaisesRegex(ValueError, "stride"):
            motion.coverage(meta, {"stride": 121})

    def test_comparison_without_installed_skills(self):
        tools = self.root/"tools"
        shutil.copytree(evidence.ROOT/"tools/vendor", tools/"vendor")
        for script in ("motion.py", "evidence.py"):
            shutil.copy(evidence.ROOT/"tools"/script, tools)
        (self.root/"tests").mkdir()
        (self.root/"tests/motion_lab.gd").write_text('const LENGTH := {"stride":3,"held":4}')

        def run(*args, code=0):
            result = subprocess.run([sys.executable, "-B", tools/"evidence.py", *args],
                                    env=dict(os.environ, CODEX_HOME=str(self.root), ANIMATION_SKILL=str(self.root)),
                                    text=True, capture_output=True)
            self.assertEqual(result.returncode, code, result.stdout+result.stderr)
            return result.stdout+result.stderr

        def frames(movie, target, start, length):
            target.mkdir()
            for i in range(length):
                (target/f"{i:04}.jpg").write_bytes(b"frame")

        fields = ["drill", "tick", "frame", *motion.FIELDS]
        fields += [bone+"_"+axis for bone in motion.BONES for axis in "xyz"]
        for label, fov in [("old", 60), ("new", 65)]:
            folder = self.root/evidence.RUNS/label
            folder.mkdir(parents=True)
            (folder/"take.mp4").touch()
            trace = folder/"take.csv"
            with trace.open("w", newline="") as stream:
                writer = csv.DictWriter(stream, fields, restval="0")
                writer.writeheader()
                for i in range(3):
                    writer.writerow(dict(drill="stride", tick=i, frame=i+1, fov=fov))
            data = dict(name=label, drill="stride", clips=evidence.drills(trace), size="640x480", side=False)
            (folder/"summary.json").write_text(json.dumps(data))
            with patch.object(motion, "frames", frames):
                motion.extract(trace, data["clips"]["stride"], "stride", motion.recording(trace, data, "stride"))

        scan = ["scan", "old", "new", "--out", "scan.json"]
        packet = ["--drill", "stride", "--take", "Before", "old", "--take", "After", "new", "--no-sheets"]
        self.assertIn("held", run(*scan, "--require", "held", code=1))
        self.assertIn("fov", run(*scan, code=1))
        self.assertIn("fov", run(*scan, "--allow", "grip", code=1))
        self.assertIn("fov", run("packet", "strict", *packet, code=1))
        self.assertIn("allowed difference", run(*scan, "--allow", "fov"))
        run("packet", "study", *packet, "--allow", "fov")
        run("brief", "study", "--refresh", "--no-sheets")
        brief = run("brief", "study")
        self.assertIn("old (legacy)", brief)
        self.assertIn("Allowed changes: fov", brief)
        self.assertIn("allowed difference at tick 0", brief)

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
