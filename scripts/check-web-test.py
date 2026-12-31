#!/usr/bin/env python3
"""Tests for scripts/check-web.py: each kind of drift, on a small web side; and the skeleton's motion in the real bundle.css.

Usage: scripts/check-web-test.py
"""
import importlib.util
import pathlib
import re
import unittest

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("check_web", HERE / "check-web.py")
cw = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cw)

GOOD = {
    "js": '/* @ds-bundle: {"namespace":"Glamor","components":[{"name":"Card"},{"name":"Pill"}]} */\n(function () {\n'
          "  var api = {\n    Card: Card,\n    Pill: Pill\n  };\n})();\n",
    "types": "export declare function Card(props: P): R;\nexport declare function Pill(props: P): R;\ndeclare global {\n  interface Window {\n"
             "    Glamor: {\n      Card: typeof Card;\n      Pill: typeof Pill;\n    };\n  }\n}\n",
    "css": ".k-card { color: var(--text); font: var(--font-sans); --c: red; border-color: var(--c); }\n",
    "cards": {"Card": "h(G.Card, null, 'G.Space.s8')"},
    "tokens": {"color": {"tokens": [{"name": "text"}]}, "type": {"families": {"sans": "x"}, "tokens": [{"name": "body"}]}},
    "system": {"namespace": "Glamor", "libraries": [{"name": "react", "version": "18.3.1"}],
               "assetGroups": {"Logos": {"name": "Logos", "files": {"a.svg": {}}}}},
    "preview": "https://cdn.jsdelivr.net/npm/react@18.3.1/umd/react.js",
}


def found(there=True, **changes):
    return cw.problems(**{**GOOD, **changes}, asset_exists=lambda group, name: there)


class CheckWebTests(unittest.TestCase):
    def one(self, text, problems):
        self.assertEqual(len(problems), 1, problems)
        self.assertIn(text, problems[0])

    def test_a_web_side_that_agrees_passes(self):
        self.assertEqual(found(), [])

    def test_a_copy_of_the_list_that_differs_fails_and_write_repairs_it(self):
        js = GOOD["js"].replace(',{"name":"Pill"}', "")
        self.one("@ds-bundle", found(js=js))
        self.assertEqual(cw.header(js, ["Card", "Pill"]), GOOD["js"])
        types = GOOD["types"].replace("      Pill: typeof Pill;\n", "")
        self.one("Window.Glamor", found(types=types))
        self.assertEqual(cw.window(types, [["Card"], ["Pill"]]), GOOD["types"])

    def test_a_component_without_a_type_and_a_type_without_a_component_fail(self):
        self.one("no `export declare function Pill`", found(types=GOOD["types"].replace("export declare function Pill(props: P): R;\n", "")))
        self.one("declares Gone", found(types="export declare function Gone(props: P): R;\n" + GOOD["types"]))

    def test_a_card_that_draws_a_missing_component_fails(self):
        self.one("draws G.Gone", found(cards={"Card": "h(G.Gone)"}))

    def test_a_variable_nothing_sets_fails(self):
        self.one("--txet", found(css=".a { color: var(--txet); }"))

    def test_design_system_json_that_does_not_match_fails(self):
        self.one("namespace", found(system={**GOOD["system"], "namespace": "Komando"}))
        self.one("react 18.3.1", found(preview="https://cdn.jsdelivr.net/npm/react@19.0.0/umd/react.js"))
        self.one("a.svg", found(there=False))

    def test_the_skeleton_moves_as_the_swift_one_and_pulses_with_reduced_motion(self):
        css = (HERE.parent / "components/bundle.css").read_text(encoding="utf-8")
        self.assertRegex(css, r"\.k-skel::after \{[^}]*animation: k-skel-sweep var\(--dur-loop-slow\) linear infinite;")
        self.assertIn("@keyframes k-skel-sweep { from { transform: translateX(-100%); } to { transform: translateX(100%); } }", css)
        self.assertIn("@keyframes k-skel-pulse { 50% { opacity: 0.5; } }", css)
        reduced = re.findall(r"@media \(prefers-reduced-motion: reduce\) \{\n.*?\n\}", css, re.S)
        self.assertTrue(any("k-skel-pulse var(--dur-loop-slow)" in r and ".k-skel::after { content: none; }" in r for r in reduced))
        # The class does the same in a card, outside the media query.
        self.assertRegex(css, r"(?m)^\.k-reduce-motion \.k-skel \{ animation: k-skel-pulse var\(--dur-loop-slow\) ")
        self.assertRegex(css, r"(?m)^\.k-reduce-motion \.k-skel::after \{ content: none; \}")


if __name__ == "__main__":
    unittest.main()
