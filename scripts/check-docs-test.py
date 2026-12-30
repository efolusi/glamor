#!/usr/bin/env python3
"""Tests for scripts/check-docs.py, on small folders made for each test.

Usage: scripts/check-docs-test.py
"""
import importlib.util
import pathlib
import tempfile
import unittest

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("check_docs", HERE / "check-docs.py")
docs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(docs)

# Built from parts, so this file holds no ID itself.
GL, RV, DT, SB = "G" + "L17", "R" + "V258", "D" + "T45", "S" + "B208"

CARD = "# Card\n\n**Scope:** general, for any app.\n\nThe basic container. In Swift: `.card()`.\n"


class CheckDocsTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, rel, text):
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8")

    def card(self, name, readme=CARD, preview=True):
        self.write(f"components/{name}/README.md", readme)
        if preview:
            self.write(f"components/{name}/preview.html", "<!doctype html>\n")

    def test_a_clean_tree_passes(self):
        self.card("Card")
        self.write("README.md", "Use `G.Space.s16`.\n")
        self.assertEqual(docs.problems(self.root), [])

    def test_a_private_row_id_in_source_docs_or_changelog_fails(self):
        self.write("Sources/Glamor/A.swift", f"// the ring ({GL})\n")
        self.write("CHANGELOG.md", f"- Fixed {RV}.\n")
        self.write("guidelines/x.md", f"See {DT}.\nAnd {SB}.\n")
        found = docs.problems(self.root)
        self.assertEqual(len(found), 4, found)
        self.assertTrue(all("private row ID" in f for f in found))

    def test_words_that_only_look_like_ids_pass(self):
        self.write("README.md", "A GLB file, an RV1 note, a DTO, GL-17 and the iPhone 18.\n")
        self.assertEqual(docs.problems(self.root), [])

    def test_an_old_token_namespace_in_docs_fails_and_the_command_k_shortcut_passes(self):
        self.write("guidelines/overview.md", "Use only `K.*`.\nThe phone has `MK.Motion`. Press ⌘K.\n")
        found = docs.problems(self.root)
        self.assertEqual(len(found), 2, found)
        self.assertTrue(all("old token namespace" in f for f in found))

    def test_a_card_without_a_preview_fails(self):
        self.card("Sidebar", preview=False)
        self.assertEqual(docs.problems(self.root), ["components/Sidebar: no preview.html"])

    def test_a_card_without_a_scope_line_fails(self):
        self.card("Pill", readme="# Pill\n\nA capsule.\n")
        self.assertEqual(docs.problems(self.root), ["components/Pill/README.md: no **Scope:** line"])

    def test_the_build_folder_and_git_are_not_read(self):
        self.write("build/x.md", GL)
        self.write(".git/x", GL)
        self.assertEqual(docs.problems(self.root), [])

    def test_a_guide_that_pins_an_older_version_fails(self):
        self.write("CHANGELOG.md", '# Changelog\n\n## v1.10.0 - 2026-01-02\n\nRollback: pin `exact: "1.9.0"`.\n\n## v1.9.0 - 2026-01-01\n')
        self.write("README.md", '.package(url: "u", exact: "1.10.0"),\n')
        self.write("guidelines/consuming.md", 'Pin it.\n.package(url: "u", exact: "1.9.0"),\n')
        found = docs.problems(self.root)
        self.assertEqual(len(found), 1, found)
        self.assertIn("guidelines/consuming.md:2: pins 1.9.0", found[0])
        self.write("guidelines/consuming.md", 'Pin it.\n.package(url: "u", exact: "1.10.0"),\n')
        self.assertEqual(docs.problems(self.root), [])

    def test_a_folder_missing_from_the_architecture_layout_fails(self):
        self.write("ARCHITECTURE.md", "| `Sources/Glamor/macOS/` | Mac |\n| `scripts/` | checks |\n")
        self.write("Sources/Glamor/macOS/A.swift", "\n")
        self.write("Sources/Glamor/Theme/B.swift", "\n")
        self.write("scripts/x.sh", "\n")
        self.write("assets/a.svg", "\n")
        self.assertEqual(docs.problems(self.root), [
            "ARCHITECTURE.md: the layout does not name `Sources/Glamor/Theme/` (a folder of the repository)",
            "ARCHITECTURE.md: the layout does not name `assets/` (a folder of the repository)",
        ])


if __name__ == "__main__":
    unittest.main()
