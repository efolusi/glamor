#!/usr/bin/env python3
"""Tests for scripts/public-api.py: what the scan counts as public API, on small Swift fixtures.

Usage: scripts/public-api-test.py
"""
import importlib.util
import pathlib
import unittest

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("public_api", HERE / "public-api.py")
api = importlib.util.module_from_spec(spec)
spec.loader.exec_module(api)


def symbols(*sources):
    return api.public_api([("f%d.swift" % i, s) for i, s in enumerate(sources)])


class PublicApiTests(unittest.TestCase):
    def test_a_public_type_and_its_public_members_are_listed_and_internal_ones_are_not(self):
        got = symbols("""
public struct Chip: View {
    public var title: String
    var hidden: Int
    public init(_ title: String, selected: Bool = false) { self.title = title }
    func internalHelper() {}
    public var body: some View { Text(title) }
}
struct Internal { public var x: Int }
""")
        self.assertEqual(got, [
            "Chip :: public init(_ title: String, selected: Bool = false)",
            "Chip :: public var body: some View",
            "Chip :: public var title: String",
            "public struct Chip: View",
        ])

    def test_members_of_a_public_extension_are_public_unless_marked_otherwise(self):
        got = symbols("""
public extension G {
    static let rail: CGFloat = 72
    private static let secret = 1
    enum Width { case narrow, wide }
}
""")
        self.assertIn("G.Width :: case narrow, wide", got)
        self.assertIn("G :: static let rail: CGFloat", got)
        self.assertFalse([x for x in got if "secret" in x])

    def test_a_default_value_is_not_written_but_a_default_argument_is(self):
        got = symbols("""
public enum Sizes {
    public static let big: CGFloat = 40
    public static func make(gap: CGFloat = 8) -> Int { 1 }
}
""")
        self.assertIn("Sizes :: public static let big: CGFloat", got)
        self.assertIn("Sizes :: public static func make(gap: CGFloat = 8) -> Int", got)

    def test_the_raw_value_of_a_case_is_written_and_other_strings_are_not(self):
        source = """
public enum Appearance: String {
    case light = "%s", dark = "dark {"
    case system
    public func name(_ prefix: String = "secret") -> String { "body" }
}
"""
        got = symbols(source % "light")
        self.assertIn('Appearance :: case light = "light", dark = "dark {"', got)
        self.assertIn("Appearance :: case system", got)
        self.assertIn('Appearance :: public func name(_ prefix: String = "") -> String', got)
        self.assertNotEqual(got, symbols(source % "day"))

    def test_a_property_without_a_written_type_shows_the_type_of_its_value(self):
        got = symbols("""
public enum Sizes {
    public static let gap = CGFloat(Tokens.space2)
    public static let count = 1_000
    public static let ratio = 0.5
    public static let name = "x = {"
    public static let isOff = Process.info["A"] != nil
    public static let title = SwiftUI.Font.system(size: 13, weight: .semibold)
    public static let radius = Radius.r12
    public static let made = Factory.make(1)
    public static let style = Style(1).bold()
    public static let areas = [
        first,
        second,
    ]
    public static let after: Int = 1
}
""")
        for line in ("gap: CGFloat", "count: Int", "ratio: Double", "name: String", 'isOff = Process.info[""] != nil',
                     "title: SwiftUI.Font", "radius = Radius.r12", "made = Factory.make(1)", "style = Style(1).bold()",
                     "areas = [ first, second, ]", "after: Int"):
            self.assertIn("Sizes :: public static let " + line, got)

    def test_a_changed_inferred_type_changes_the_output(self):
        self.assertNotEqual(symbols("public enum S { public static let a = CGFloat(8) }"),
                            symbols("public enum S { public static let a = Double(8) }"))

    def test_a_protocol_requirement_and_its_accessors_are_public(self):
        got = symbols("""
public protocol Source {
    var count: Int { get }
    var name: String { get set }
    func fetch() async throws -> [Int]
}
""")
        self.assertIn("Source :: var count: Int { get }", got)
        self.assertIn("Source :: var name: String { get set }", got)
        self.assertIn("Source :: func fetch() async throws -> [Int]", got)

    def test_a_multi_line_signature_is_one_line(self):
        got = symbols("""
public extension View {
    func glass(
        _ shape: some Shape,
        tint: Color? = nil
    ) -> some View { self }
}
""")
        self.assertIn("View :: func glass(_ shape: some Shape, tint: Color? = nil) -> some View", got)

    def test_availability_and_a_condition_are_part_of_the_line(self):
        got = symbols("""
#if os(macOS)
@available(macOS 26, *)
public struct Edge {}
#else
public struct Other {}
#endif
""")
        self.assertIn("@available(macOS 26, *) public struct Edge  [os(macOS)]", got)
        self.assertIn("public struct Other  [!(os(macOS))]", got)

    def test_a_conformance_added_to_a_public_type_in_another_file_is_listed(self):
        got = symbols("public struct Place {}", "extension Place: Hashable {}\nextension Hidden: Hashable {}")
        self.assertIn("extension Place: Hashable", got)
        self.assertFalse([x for x in got if "Hidden" in x])

    def test_braces_and_keywords_in_strings_and_comments_do_not_count(self):
        got = symbols('''
public struct A {
    // public var ghost: Int
    /* public var ghost2: Int { */
    public var text: String { "} public var ghost3: Int {" }
    public var real: Int { 1 }
}
''')
        self.assertEqual([x for x in got if "ghost" in x], [])
        self.assertIn("A :: public var real: Int", got)

    def test_a_nested_public_type_is_listed_with_its_parent(self):
        got = symbols("""
public enum Outer {
    public struct Inner { public var x: Int }
    struct Hidden { public var y: Int }
}
""")
        self.assertIn("Outer :: public struct Inner", got)
        self.assertIn("Outer.Inner :: public var x: Int", got)
        self.assertFalse([x for x in got if "Hidden" in x or " y" in x])

    def test_a_rename_changes_the_output(self):
        before = symbols("public struct Chip { public var x: Int }")
        after = symbols("public struct Pill { public var x: Int }")
        self.assertNotEqual(before, after)


if __name__ == "__main__":
    unittest.main()
