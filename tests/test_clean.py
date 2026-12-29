from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


class CleanTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / "tools").mkdir()
        for path in ("Makefile", "tools/clean.py"):
            shutil.copy(Path(__file__).resolve().parents[1] / path, self.root / path)

    def write(self, name):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(name)
        return path

    def make(self, target, *args, success=True):
        result = subprocess.run(
            ["make", "--no-print-directory", target, f"PYTHON={sys.executable}", *args],
            cwd=self.root, capture_output=True, text=True,
        )
        self.assertEqual(result.returncode == 0, success, result.stderr)
        return result.stdout

    def test_preview_and_cleanup_agree(self):
        outputs = [
            "build/experiment.log", "build/Notices.txt", "build/checks/results.tsv",
            "build/checks/motion-engine.log", "build/gauntlet/frames.csv",
            "build/gauntlet/bout.avi", "build/gauntlet/match/frame-0001.png",
            "build/gauntlet/screens/800x450/title.png", "build/forest/nursery/plants-1.png",
            "build/explorer/ranger/front.png", "build/review/play/frame-0012.png",
            "build/traversal/attack/0023.jpg", "build/line-review/leap.png",
            "build/motion/run.csv", "build/motion/take.avi", "build/motion/take.csv",
            "build/motion/rally.avi", "build/motion/violet.avi",
        ]
        saved = [
            "game/assets/iron.png", "docs/review/match.jpg", "build/render-upgrade/index.html",
            "build/render-upgrade/phase-before/start0.png", "build/render-upgrade/verification.md",
            "build/render-upgrade/rendering.patch", "build/render-upgrade/rally-final/rally.mp4",
            "build/evidence/render-dash-verified/take.avi", "build/evidence/render-verified/match.log",
            "build/evidence/violet-crossing/violet.avi",
            "build/home/export_templates/macos.zip", "build/tools/bin/python",
            "build/delivery/game.zip", "build/other/bout.avi", "build/checks/notes.txt",
            "build/gauntlet/experiment/frame-0001.png", "build/gauntlet/screens/saved/title.png",
            "build/motion/.new.1234/take.avi", "build/motion/keep.avi", "custom/take.csv",
        ]
        for name in outputs + saved:
            self.write(name)
        preview = self.make("clean-preview").splitlines()
        self.assertCountEqual(preview[:-1], outputs)
        for name in outputs:
            self.assertTrue((self.root / name).exists())
        self.make("clean", "MOTION_DIR=custom")
        for name in outputs:
            self.assertFalse((self.root / name).exists(), name)
        self.assertIn("Removed 0 files", self.make("clean"))
        for name in saved:
            self.assertEqual((self.root / name).read_text(), name)

    def test_missing_build_is_a_noop(self):
        self.assertIn("Removed 0 files", self.make("clean"))
        self.assertFalse((self.root / "build").exists())

    def test_refuses_redirected_build(self):
        saved = self.write("outside/import.log")
        build = self.root / "build"
        build.symlink_to(saved.parent, target_is_directory=True)
        for target in ("clean", "clean-preview"):
            self.make(target, success=False)
        self.assertEqual(saved.read_text(), "outside/import.log")
        build.unlink()
        self.write("build")
        self.make("clean", success=False)
        self.assertEqual(build.read_text(), "build")

    def test_nested_links_cannot_redirect_deletion(self):
        saved = self.write("outside/results.tsv")
        frame = self.write("outside/frame-0001.png")
        self.write("build/gauntlet/bout.avi")
        links = ["build/checks", "build/gauntlet/match", "build/import.log"]
        for name in links:
            (self.root / name).symlink_to(saved if name.endswith(".log") else saved.parent)
        self.make("clean")
        for name in links:
            self.assertTrue((self.root / name).is_symlink())
        self.assertEqual(saved.read_text(), "outside/results.tsv")
        self.assertEqual(frame.read_text(), "outside/frame-0001.png")
