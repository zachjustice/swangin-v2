"""Run with python3 -m unittest discover -s tests. No Godot or display needed."""

import csv
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from tools import evidence


class EvidenceTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def test_frame_numbers_and_camera_cuts(self):
        path = self.root / "take.csv"
        path.write_text("drill,tick,frame,eye_x,eye_y,eye_z\n"
                        "dash,0,42,0,0,0\ndash,1,43,0,0,0.4\n"
                        "jump,0,84,90,0,0\njump,1,85,90,0,0.2\n")
        clips = evidence.drills(path)
        self.assertEqual(clips["dash"]["start"], 41)
        self.assertEqual(clips["jump"]["eye_step_m"], 0.2)
        path.write_text(path.read_text().replace("jump,1,85", "jump,1,86"))
        with self.assertRaises(ValueError):
            evidence.drills(path)

    def test_mismatched_comparison_leaves_report_intact(self):
        path = self.root / "index.html"
        path.write_text("last good viewer")
        take = dict(name="new", size="1920x1080", side=True, clips={"dash": {"ticks": 116}})
        for change in [dict(side=False), dict(size="1280x720"), dict(clips={"dash": {"ticks": 115}})]:
            with self.assertRaises(ValueError):
                evidence.report(self.root, take, dict(take, name="old", **change))
            self.assertEqual(path.read_text(), "last good viewer")

    def test_selected_checks_and_false_success(self):
        script = self.root / "tools/check.sh"
        script.parent.mkdir()
        shutil.copy(evidence.ROOT / "tools/check.sh", script)
        engine = self.root / "godot"
        engine.write_text('#!/bin/sh\necho "$@"\necho "$OUTPUT"\n')
        engine.chmod(0o755)

        def check(*names, output="Motion lab  completed"):
            env = dict(os.environ, GODOT=str(engine), OUTPUT=output)
            return subprocess.run([script, *names], env=env, capture_output=True).returncode

        results = self.root / "build/checks/results.tsv"
        self.assertEqual(check("motion", "motion-90"), 0)
        with results.open() as stream:
            rows = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual([r["fps"] for r in rows], ["60", "90"])
        for row in rows:
            self.assertIn("--fixed-fps " + row["fps"], (self.root / row["log"]).read_text())
        previous = results.read_bytes()
        self.assertEqual(check("motion", "typo"), 2)
        self.assertEqual(results.read_bytes(), previous)
        for output in ("timeout", "SCRIPT ERROR: failed\nMotion lab  completed"):
            self.assertEqual(check("motion", output=output), 1)
            self.assertIn("\tfail\t", results.read_text())
