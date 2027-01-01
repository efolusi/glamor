#!/usr/bin/env python3
"""Tests for scripts/component-pages.py: which Swift names on a component page it accepts, on small pages.

Usage: scripts/component-pages-test.py
"""
import importlib.util
import pathlib
import unittest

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

    def test_public_views_are_read_by_what_they_conform_to(self):
        api = ("public struct Plain: View  [os(iOS)]\n"
               "public struct Generic<Value: View, Menu: View>: View  [os(macOS)]\n"
               "public struct Ring: ViewModifier  [os(macOS)]\n"
               "public struct Drag: NSViewRepresentable  [os(macOS)]\n"
               "Plain :: public struct Inner: Equatable, View\n"
               "public struct Look: LabelStyle  [os(macOS)]\n"
               "public struct Holder<Content: View>: Sendable\n"
               "public struct Bare  [os(macOS)]\n"
               "public enum Kind: Sendable\n"
               "Plain :: public var body: some View  [os(iOS)]\n")
        self.assertEqual(pages.public_views(api), {"Plain", "Generic", "Ring", "Drag", "Inner"})

    def test_a_guide_without_the_table_fails(self):
        self.assertEqual(pages.pageless("# Guide\n", {"IconTile"}), ["no part is named in the table of `What Glamor owns`"])


if __name__ == "__main__":
    unittest.main()
