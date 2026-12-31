#!/usr/bin/env python3
"""Tests for scripts/tokens-json.py: the value each kind of entry gets, on small Swift sources.

Usage: scripts/tokens-json-test.py
"""
import importlib.util
import pathlib
import unittest

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("tokens_json", HERE / "tokens-json.py")
tj = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tj)

GENERATED = """
public enum GlamorTokens {
    public enum Color {
        public static let surfacePage = ColorPair(light: RGBA(1.0, 1.0, 1.0, 1.0), dark: RGBA(0.0, 0.0, 0.0, 1.0))
        public static let textMuted = ColorPair(light: RGBA(1.0, 0.0, 0.0, 1.0), dark: RGBA(0.0, 1.0, 0.0, 0.5), increasedLight: RGBA(0.0, 0.0, 1.0, 1.0))
    }
    public enum Length {
        public static let space2: Double = 8.0
        public static let textSm: Double = 13.0
        public static let shiftXl: Double = 32.0
    }
    public enum Number {
        public static let motionEnterScaleSm: Double = 0.97
    }
    public enum Duration {
        public static let durFast: Double = 0.12
        public static let holdNotice: Double = 8.0
    }
}
"""
MAC = """
public enum G {
    public static let window = Color(T.surfacePage)   // a comment { with a brace
    public static let text3 = Color(T.textMuted)
    public static let quiet = Color(T.textMuted, increased: false)
    public enum Space {
        public static let s4: CGFloat = 4
        public static let labelIcon = CGFloat(GlamorTokens.Length.space2)
    }
    public enum Row {
        public static let gap: CGFloat = Space.s4
    }
    public enum Font {
        public static let body = SwiftUI.Font.system(size: S.textSm, weight: .medium)
    }
    public enum Opacity {
        public static let ring: Double = 0.70
    }
    public enum Shadow {
        public static let panel = ShadowStyle(color: .black.opacity(0.2), radius: 12, y: 2)
    }
    public enum Resize {
        public static let sidebar = ResizeArea(key: "sidebar", min: 200, ideal: 256, max: 320)
    }
}
public extension G {
    enum Motion {
        public static let fast: Animation = .easeOut(duration: GlamorTokens.Duration.durFast)
        public static let noticeHold: Duration = .seconds(GlamorTokens.Duration.holdNotice)
        public static let shiftXl: CGFloat = CGFloat(GlamorTokens.Length.shiftXl)
        public static let enterScaleSm: CGFloat = CGFloat(GlamorTokens.Number.motionEnterScaleSm)
    }
}
enum Other { static let s4: CGFloat = 99 }
"""
IOS = "public enum G {\n    public static let readableWidth: CGFloat = 672\n    public static let window: CGFloat = 1\n}\n"
SWIFT = tj.Swift([MAC, IOS], GENERATED)


def value(family, source):
    return tj.written(family, {"name": "x", "from": source}, SWIFT)


class TokensJsonTests(unittest.TestCase):
    def test_a_colour_gets_its_themes_and_its_increased_pair_only_when_that_differs(self):
        self.assertEqual(value("color", "G.window"), {"value": {"light": "#ffffff", "dark": "#000000"}, "increased": None})
        self.assertEqual(value("color", "G.text3"), {"value": {"light": "#ff0000", "dark": "#00ff0080"},
                                                     "increased": {"light": "#0000ff", "dark": "#00ff0080"}})
        self.assertIsNone(value("color", "G.quiet")["increased"])

    def test_a_length_follows_a_literal_a_vendored_value_or_another_token(self):
        self.assertEqual(value("spacing", "G.Space.s4"), {"value": "4px"})
        self.assertEqual(value("spacing", "G.Space.labelIcon"), {"value": "8px"})
        self.assertEqual(value("size", "G.Row.gap"), {"value": "4px"})
        self.assertEqual(value("size", "G.Resize.sidebar.min to G.Resize.sidebar.max"), {"value": "200px to 320px"})

    def test_a_name_only_ios_has_is_found_and_the_mac_wins_otherwise(self):
        self.assertEqual(value("size", "G.readableWidth"), {"value": "672px"})
        self.assertIn("light", value("color", "G.window")["value"])

    def test_type_opacity_shadow_and_motion(self):
        self.assertEqual(value("type", "G.Font.body"), {"fontSize": "13px", "fontWeight": 500})
        self.assertEqual(value("opacity", "G.Opacity.ring"), {"value": "0.7"})
        self.assertEqual(value("shadow", "G.Shadow.panel"), {"value": "0 2px 24px #00000033"})
        self.assertEqual(value("motion", "G.Motion.fast"), {"value": "120ms"})
        self.assertEqual(value("motion", "G.Motion.noticeHold"), {"value": "8s"})
        self.assertEqual(value("motion", "G.Motion.shiftXl"), {"value": "32px"})
        self.assertEqual(value("motion", "G.Motion.enterScaleSm"), {"value": "0.97"})

    def test_a_drifted_value_is_reported_and_corrected(self):
        tokens = {"spacing": {"tokens": [{"name": "space-4", "from": "G.Space.s4", "value": "5px"}]}}
        changed, wrong = tj.sync(tokens, SWIFT)
        self.assertEqual((len(changed), wrong), (1, []))
        self.assertEqual(tokens["spacing"]["tokens"][0]["value"], "4px")
        self.assertEqual(tj.sync(tokens, SWIFT), ([], []))

    def test_an_entry_without_a_source_or_with_an_unknown_one_is_wrong_and_a_local_one_is_not(self):
        tokens = {"size": {"tokens": [{"name": "typed", "value": "4px"}, {"name": "gone", "from": "G.Space.s5", "value": "5px"},
                                      {"name": "tint-red", "value": "#f00"}]}}
        changed, wrong = tj.sync(tokens, SWIFT)
        self.assertEqual(changed, [])
        self.assertEqual([w.split(":")[0] for w in wrong], ["typed", "gone"])


if __name__ == "__main__":
    unittest.main()
