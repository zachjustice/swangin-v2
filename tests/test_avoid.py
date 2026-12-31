from pathlib import Path
import unittest

from tools.avoid import rules, violations


class AvoidTests(unittest.TestCase):
    checks = list(rules(Path("GLOSSARY.md").read_text()))

    def test_glossary_is_the_source(self):
        checks = list(rules("**Widget**:\nA thing.\n_Avoid_: Gadget, spare part"))
        self.assertEqual(list(violations("Gadgetry\nGADGET and spare parts", checks)),
                         [(2, "GADGET", "Widget"), (2, "spare parts", "Widget")])

    def test_game_terms(self):
        for text, preferred in [
            ("Explorers", "Ranger"), ("climber", "Ranger"), ("handholds", "Anchor"),
            ("next grip", "Anchor"), ("two matches", "Round"), ("a duel", "Round"),
            ("the bout", "Round"), ("score limit", "Round target"), ("sword shield", "Guard"),
            ("fall count", "Death"), ("kills", "KO"), ("earn a point", "KO"),
            ("round reset", "Recall"),
        ]:
            with self.subTest(text=text):
                self.assertEqual([p for _, _, p in violations(text, self.checks)], [preferred])

    def test_legitimate_uses(self):
        text = ("Match the inputs. The settings match. The ranger grips a ledge.\n"
                "A spawn shield protects you. Aim at a point during a fall.\n"
                "A grapple aim point and a sword grip. A fatal fall ends a life.")
        self.assertEqual(list(violations(text, self.checks)), [])

    def test_markdown(self):
        text = ("[**Explorer**](climber.gd) `make explorers`\n"
                "~~~sh\nmake explorers\n~~~\n"
                "```\nmatch\n```\n_Avoid_: Explorer\n[duel](match.md)")
        self.assertEqual(list(violations(text, self.checks)),
                         [(1, "Explorer", "Ranger"), (9, "duel", "Round")])
