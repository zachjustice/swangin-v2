from pathlib import Path
import unittest

from tools.no_comments import comments


class CommentTests(unittest.TestCase):
    def test_comments(self):
        for name, code in [
            ("a.py", 'x = "#" # note'),
            ("a.py", '"""note"""'),
            ("a.gd", 'print("#") # note'),
            ("a.gd", "## note"),
            ("a.gdshader", "void fragment() {} // note"),
            ("a.gdshaderinc", "/* note */"),
            ("a.glsl", "/* note */"),
            ("a.command", "# note"),
            ("a.sh", 'echo "$#" # note'),
            ("Makefile", "run: # note"),
            ("a.html", "<!-- note -->"),
            ("a.html", "<script>/* note */</script>"),
            ("project.godot", "; note"),
        ]:
            with self.subTest(name=name, code=code):
                self.assertEqual(list(comments(Path(name), "\n" + code)), [2])

    def test_literals_and_directives(self):
        for name, code in [
            ("a.sh", "#!/bin/sh\necho $# ${name#prefix}"),
            ("a.py", '#!/usr/bin/env python3\nx = "#"'),
            ("a.gd", 'var x = """\n#\n"""'),
            ("a.gdshader", '#include "res://x.gdshaderinc"'),
            ("a.glsl", "#[compute]\n#version 450"),
            ("a.html", '<a href="https://example.com">'),
        ]:
            with self.subTest(name=name):
                self.assertEqual(list(comments(Path(name), code)), [])
