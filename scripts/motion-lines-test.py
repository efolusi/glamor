#!/usr/bin/env python3
"""Tests for scripts/motion-lines.py: which Motion lines it accepts, on small pages and views.

Usage: scripts/motion-lines-test.py
"""
import importlib.util
import pathlib
import unittest

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("motion_lines", HERE / "motion-lines.py")
ml = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ml)

TOKENS = {"motion-fast", "motion-base", "motion-progress", "hold-confirm"}
BAR = "public struct Bar: View {\n    var body: some View { Color.red.gAnimation(.progress, value: v) }\n}\n"
STILL = "public struct Bar: View {\n    // .gAnimation(.fast, value: v)\n    var body: some View { Color.red }\n}\n"


def problems(line, *swift):
    return ml.problems({"Bar": "# Bar\n\n%s\n" % line}, swift, TOKENS)


class MotionLinesTests(unittest.TestCase):
    def test_a_line_that_names_the_views_token_passes(self):
        self.assertEqual(problems("- Motion: a new value → motion-progress (the fill).", BAR), [])

    def test_another_token_than_the_views_fails_both_ways(self):
        found = problems("- Motion: a new value → motion-base (the fill).", BAR)
        self.assertEqual(len(found), 2, found)

    def test_none_fails_when_the_view_moves_and_passes_when_it_does_not(self):
        self.assertEqual(len(problems("- Motion: none.", BAR)), 1)
        self.assertEqual(problems("- Motion: none.", STILL), [])

    def test_a_still_view_may_name_a_token_only_when_the_app_moves_it(self):
        self.assertEqual(len(problems("- Motion: arrives → motion-base.", STILL)), 1)
        self.assertEqual(problems("- Motion: the app moves it: arrives → motion-base.", STILL), [])

    def test_the_reduce_motion_fade_of_a_moving_view_may_be_named(self):
        view = BAR.replace(".progress", ".base")
        self.assertEqual(problems("- Motion: arrives → motion-base. Reduce Motion: a motion-fast fade.", view), [])

    def test_a_helper_and_a_type_in_bold_are_read(self):
        bar = "struct Bar: View {\n    var body: some View { BarFill() }\n}\n"
        helper = "struct BarFill: View {\n    func f() { withGAnimation(.fast) { } }\n}\n"
        copy = "struct CopyButton: View {\n    let hold = G.Motion.confirmHold\n}\n"
        self.assertEqual(problems("- Motion: motion-fast; a **CopyButton** stays for hold-confirm.", bar, helper, copy), [])
        self.assertEqual(len(problems("- Motion: none; a **CopyButton** is still.", bar, helper, copy)), 2)

    def test_a_token_that_does_not_exist_fails(self):
        self.assertEqual(len(problems("- Motion: the app moves it with motion-warp.", STILL)), 1)

    def test_a_moving_view_no_card_covers_fails(self):
        self.assertEqual(len(problems("No line here.", BAR)), 1)


if __name__ == "__main__":
    unittest.main()
