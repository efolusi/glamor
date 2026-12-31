#!/usr/bin/env python3
"""Tests for scripts/check-motion.sh: which lines it fails, on small Swift folders made for each test.

Usage: scripts/check-motion-test.py
"""
import pathlib
import subprocess
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "check-motion.sh"


def check(files):
    """(exit code, output) of the check on a folder with these files."""
    with tempfile.TemporaryDirectory() as tmp:
        for name, text in files.items():
            path = pathlib.Path(tmp) / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
        run = subprocess.run(["bash", str(SCRIPT), tmp], capture_output=True, text=True)
        return run.returncode, run.stdout


class CheckMotionTests(unittest.TestCase):
    def test_a_literal_curve_an_effect_that_moves_or_a_typed_wait_fails(self):
        for line in ("withAnimation(.easeOut) { }", ".animation(.spring, value: x)", ".scaleEffect(on ? 1 : 0.9)",
                     ".rotationEffect(.degrees(90))", ".symbolEffect(.bounce, value: x)", ".contentTransition(.numericText())",
                     ".matchedGeometryEffect(id: 1, in: ns)", ".phaseAnimator([1, 2]) { }", ".keyframeAnimator(initialValue: 0) { }",
                     "try? await Task.sleep(for: .seconds(1.5))", "try? await Task.sleep(for: .milliseconds(300))",
                     "try? await Task.sleep(nanoseconds: 300)"):
            code, out = check({"macOS/View.swift": "    %s\n" % line})
            self.assertEqual(code, 1, line)
            self.assertIn("View.swift:1:", out, line)

    def test_the_tokens_and_a_wait_by_a_token_pass(self):
        code, out = check({"macOS/View.swift": ".gAnimation(.fast, value: x)\n.gTransition(.fade)\nwithGAnimation(.fast) { }\n"
                                               "try? await Task.sleep(for: G.Motion.confirmHold)\n"})
        self.assertEqual(code, 0, out)

    def test_the_files_that_hold_the_tokens_pass(self):
        for name in ("Motion/Motion.swift", "iOS/Motion+iOS.swift", "iOS/PhoneMotion+iOS.swift"):
            code, out = check({name: "static let fast: Animation = .easeOut(duration: 0.12)\n.transition(.opacity)\n"})
            self.assertEqual(code, 0, out)

    def test_a_file_whose_name_only_ends_like_a_token_file_fails(self):
        self.assertEqual(check({"macOS/SlowMotion.swift": ".transition(.opacity)\n"})[0], 1)

    def test_a_reviewed_line_passes_in_its_file_only_and_only_as_written(self):
        line = ".contentTransition(.symbolEffect(.replace))"
        self.assertEqual(check({"macOS/Feedback.swift": "    %s\n" % line})[0], 0)
        self.assertEqual(check({"macOS/Lists.swift": "    %s\n" % line})[0], 1)
        self.assertEqual(check({"macOS/Feedback.swift": "    %s.scaleEffect(2)\n" % line})[0], 1)


if __name__ == "__main__":
    unittest.main()
