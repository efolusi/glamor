#!/usr/bin/env python3
"""Tests for scripts/component-pages.py: which Swift names on a component page it accepts, on small pages.

Usage: scripts/component-pages-test.py
"""
import contextlib
import importlib.util
import io
import pathlib
import tempfile
import unittest
from unittest import mock

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("component_pages", HERE / "component-pages.py")
pages = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pages)

API = """# header line: public struct NotAType
public struct IconTile: View  [os(macOS)]
public struct Banner<Actions: View>: View  [os(macOS)]
Banner :: public enum Kind  [os(macOS)]
IconTile :: public init(symbol: String)  [os(macOS)]
"""
KNOWN = pages.public_types(API)
API_NAMES = API + "View :: func primaryButton() -> some View  [os(macOS)]\nView :: func gAnimation<V>(_ t: MotionToken, value: V) -> some View  [os(macOS)]\n"
NAMES = pages.public_names(API_NAMES)


class ComponentPagesTests(unittest.TestCase):
    def test_public_types_are_read_from_the_api_file_with_nested_ones_and_not_from_comments(self):
        self.assertEqual(KNOWN, {"IconTile", "Banner", "Kind"})

    def test_a_page_that_names_a_public_type_passes(self):
        self.assertEqual(pages.unknown("A tile. In Swift: `IconTile(symbol: s)`.\n", KNOWN), [])

    def test_a_page_that_claims_swift_for_a_type_the_package_lacks_fails(self):
        page = "A card. In Swift: `TargetCard(target: t)`, built on `IconTile`.\n"
        self.assertEqual(pages.unknown(page, KNOWN), ["TargetCard"])

    def test_a_bare_type_name_in_a_code_span_counts_and_a_path_or_token_does_not(self):
        page = "In Swift it is `RootView`, see `Sources/Glamor/x.swift` and `K.Width`.\n"
        self.assertEqual(pages.unknown(page, KNOWN), ["RootView"])

    def test_system_types_pass(self):
        self.assertEqual(pages.unknown("In Swift: `Toggle(\"On\", isOn: $on)` in a `Button(\"Go\") {}`.\n", KNOWN), [])

    def test_the_code_block_after_an_in_swift_colon_is_read(self):
        page = "A bar. In Swift:\n\n```swift\nCommandBar(text: $t) {\n    IconTile(symbol: s)\n}\n```\n"
        self.assertEqual(pages.unknown(page, KNOWN), ["CommandBar"])

    def test_a_page_without_an_in_swift_passage_names_nothing(self):
        page = "A card. Not in the Swift package yet.\n\n**Provide:** `TargetCard(target: t)` on the web card.\n"
        self.assertEqual(pages.unknown(page, KNOWN), [])

    def test_a_page_named_after_a_public_type_needs_no_availability_line(self):
        self.assertFalse(pages.says_nothing_about_swift("IconTile", "A tile.\n", KNOWN, NAMES))

    def test_a_page_whose_name_the_package_lacks_and_that_says_nothing_fails(self):
        self.assertTrue(pages.says_nothing_about_swift("Popover", "The panel of a popover.\n", KNOWN, NAMES))

    def test_not_in_the_swift_package_yet_passes(self):
        page = "A sheet. Not in the Swift package yet: an app draws it with its own view.\n"
        self.assertFalse(pages.says_nothing_about_swift("Sheet", page, KNOWN, NAMES))

    def test_an_in_swift_passage_that_names_the_api_under_another_name_passes(self):
        page = "Three styles.\n\nIn Swift: `.primaryButton()`, `.secondaryButton()` and `.ghostButton()`.\n"
        self.assertFalse(pages.says_nothing_about_swift("Button", page, KNOWN, NAMES))

    def test_in_swift_without_any_code_does_not_count(self):
        page = "A chip. In Swift it is drawn by the app.\n"
        self.assertTrue(pages.says_nothing_about_swift("Chip", page, KNOWN, NAMES))

    def test_public_names_hold_members_and_types(self):
        self.assertTrue({"primaryButton", "gAnimation", "IconTile", "Kind"} <= NAMES)

    def test_in_swift_with_code_that_names_nothing_public_does_not_count(self):
        page = "A chip. In Swift: `Button(name) { }.chipStyle()`.\n"
        self.assertTrue(pages.says_nothing_about_swift("Chip", page, KNOWN, NAMES))

    def test_a_with_function_the_package_does_not_make_public_fails(self):
        page = "Use `gAnimation(.base, value: v)` and `withGAnimation(.base) { }`.\n"
        self.assertEqual(pages.private_functions(page, NAMES), ["withGAnimation"])

    def test_a_g_function_the_package_lacks_fails_and_system_with_functions_pass(self):
        page = "Never `withAnimation(.easeIn) { }`; use `gTransition(.appear)`.\n```swift\nwithGFade { }\n```\n"
        self.assertEqual(pages.private_functions(page, NAMES), ["gTransition", "withGFade"])


    GUIDE = ("# Guide\n\n## What Glamor owns\n\n| Area | Mac |\n|---|---|\n| Controls | `IconTile`, `Page` and `G` |\n\n"
             "### Parts without a page of their own\n\n| Part | Where |\n|---|---|\n| `G` | The tokens |\n\n## Setup\n\n| `Other` | x |\n")

    def test_a_part_of_the_guide_without_a_page_or_a_row_fails(self):
        self.assertEqual(pages.pageless(self.GUIDE, {"IconTile"}),
                         ["`Page` has no components/Page/README.md and no row in `Parts without a page of their own`"])

    def test_a_part_with_a_page_or_a_row_passes(self):
        self.assertEqual(pages.pageless(self.GUIDE, {"IconTile", "Page"}), [])

    def test_a_row_for_a_part_that_has_a_page_fails(self):
        self.assertEqual(pages.pageless(self.GUIDE, {"IconTile", "Page", "G"}),
                         ["`G` has a page, so its row in `Parts without a page of their own` goes"])

    def test_a_public_view_outside_the_guides_table_needs_a_page_or_a_row_too(self):
        self.assertEqual(pages.pageless(self.GUIDE, {"IconTile", "Page"}, {"Hairline", "IconTile"}),
                         ["`Hairline` has no components/Hairline/README.md and no row in `Parts without a page of their own`"])

    def test_a_row_for_a_part_the_package_does_not_have_fails(self):
        guide = self.GUIDE.replace("| `G` | The tokens |", "| `G` | The tokens |\n| `Gone` | Nowhere |")
        self.assertEqual(pages.pageless(guide, {"IconTile", "Page"}),
                         ["`Gone` has a row in `Parts without a page of their own` and is neither a public view nor in the table above it"])

    def test_a_row_for_a_public_view_outside_the_guides_table_passes(self):
        guide = self.GUIDE.replace("| `G` | The tokens |", "| `G` | The tokens |\n| `Hairline` | On a page |")
        self.assertEqual(pages.pageless(guide, {"IconTile", "Page"}, {"Hairline"}), [])

    def test_every_form_of_a_public_view_is_read(self):
        for line, name in [
            ("public struct Plain: View  [os(iOS)]", "Plain"),
            ("public struct Generic<Value: View, Menu: View>: View  [os(macOS)]", "Generic"),
            ("public struct Deep<Item: Box<Int>>: View", "Deep"),
            ("public struct Pair<A>: View where A: Equatable", "Pair"),
            ("public struct Second: Equatable, View", "Second"),
            ("Plain :: public struct Inner: View", "Inner"),
            ("public struct Dotted: SwiftUI.View", "Dotted"),
            ("public enum Choice: View", "Choice"),
            ("public class Open: View", "Open"),
            ("public final class Last: View", "Last"),
            ("Plain :: final public class First: View  [os(macOS)]", "First"),
            ("extension Place: View", "Place"),
            ("extension Plain.Part: View  [os(macOS)]", "Part"),
            ("public struct Ring: ViewModifier  [os(macOS)]", "Ring"),
            ("public struct MacView: NSViewRepresentable  [os(macOS)]", "MacView"),
            ("public struct PhoneView: UIViewRepresentable  [os(iOS)]", "PhoneView"),
            ("public struct MacPage: NSViewControllerRepresentable  [os(macOS)]", "MacPage"),
            ("public struct PhonePage: UIViewControllerRepresentable  [os(iOS)]", "PhonePage"),
        ]:
            with self.subTest(line):
                self.assertEqual(pages.public_views(line + "\n"), {name})

    def test_a_type_that_is_no_view_is_left_out(self):
        for line in ["public struct Look: LabelStyle  [os(macOS)]", "public struct Line: Shape", "public struct Holder<Content: View>: Sendable",
                     "public struct Later<A>: Sendable where A: Equatable, View", "public struct Bare  [os(macOS)]", "public enum Kind: Sendable",
                     "extension Place: Hashable", "Drag :: final public class DragView: NSView  [os(macOS)]",
                     "Plain :: public var body: some View  [os(iOS)]", "View :: func card() -> some View"]:
            with self.subTest(line):
                self.assertEqual(pages.public_views(line + "\n"), set())

    def run_main(self, guide):
        """`main` on a small repository that has one page, IconTile, and the public views IconTile and Hairline."""
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            for path, text in {"public-api.txt": "public struct Hairline: View\npublic struct IconTile: View\n", "README.md": "# Kit\n",
                               "guidelines/consuming.md": guide, "components/IconTile/README.md": "# IconTile\n"}.items():
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_text(text)
            out = io.StringIO()
            with mock.patch.object(pages, "ROOT", root), contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
                return pages.main(), out.getvalue()

    def test_main_fails_on_a_public_view_the_guide_does_not_name(self):
        guide = self.GUIDE.replace("`IconTile`, `Page` and `G`", "`IconTile` and `G`")
        status, out = self.run_main(guide)
        self.assertEqual(status, 1)
        self.assertIn("guidelines/consuming.md: `Hairline` has no components/Hairline/README.md", out)
        status, out = self.run_main(guide.replace("| `G` | The tokens |", "| `G` | The tokens |\n| `Hairline` | On a page |"))
        self.assertEqual(status, 0, out)

    def test_a_guide_without_the_table_fails(self):
        self.assertEqual(pages.pageless("# Guide\n", {"IconTile"}), ["no part is named in the table of `What Glamor owns`"])


if __name__ == "__main__":
    unittest.main()
