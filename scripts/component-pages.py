#!/usr/bin/env python3
"""Checks that a component page names only Swift types the package has.

A page under components/<Name>/README.md tells an app how to draw the part in Swift with a passage that starts
"In Swift". Every type that passage names as code (`TargetCard(target: t)`, `RootView`) must be a public type in
public-api.txt or a system type, so a page never promises a part the package does not ship. A page whose part is
not in the package says "Not in the Swift package yet" and has no "In Swift" passage.

A page whose folder name is not a public type says which: "Not in the Swift package yet", or an "In Swift" passage
that names the API it ships under (`.primaryButton()`, `SegmentedControl`). A page that says neither fails.

What it reads: the paragraph that holds "In Swift" (up to the next blank line), plus the fenced code block right after
it when that paragraph ends with a colon. In it, a name is a code span that is one capitalised word (`RootView`), or a
capitalised word right before "(" inside a code span or the block.

Usage: scripts/component-pages.py    # exit 1 and one line per unknown name
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

# Types of SwiftUI, AppKit and Foundation that a page may name: they ship with the system, not with Glamor.
SYSTEM = {"Button", "Color", "HSplitView", "Image", "NSTableView", "Picker", "SecureField", "Text", "TextField",
          "Toggle", "UserDefaults"}

TYPE = re.compile(r"\bpublic\b.*?\b(?:struct|enum|class|protocol|actor|typealias)\s+([A-Za-z_][A-Za-z0-9_]*)")
SPAN = re.compile(r"`([^`\n]+)`")
NAME = re.compile(r"(?:^|(?<=[^A-Za-z0-9_.]))([A-Z][A-Za-z0-9_]*)(?=\()")
WHOLE = re.compile(r"^([A-Z][a-z][A-Za-z0-9_]*)$")


def public_types(api_text):
    """The names of every public type in public-api.txt, nested ones included."""
    return {m.group(1) for line in api_text.splitlines() if not line.startswith("#") for m in [TYPE.search(line)] if m}


def swift_passages(page):
    """The text of each "In Swift" passage of a page."""
    out = []
    paras = re.split(r"\n\s*\n", page)
    for i, p in enumerate(paras):
        if "In Swift" not in p:
            continue
        text = p[p.index("In Swift"):]
        if text.rstrip().endswith(":") and i + 1 < len(paras) and paras[i + 1].lstrip().startswith("```"):
            text += "\n" + paras[i + 1]
        out.append(text)
    return out


def named_types(passage):
    """The type names a passage writes as code: in code spans and in a fenced block."""
    code = SPAN.findall(passage)
    code += [b for b in re.findall(r"```[a-z]*\n(.*?)```", passage, re.S)]
    names = set()
    for c in code:
        names.update(NAME.findall(c))
        m = WHOLE.match(c.strip())
        if m:
            names.add(m.group(1))
    return names


def unknown(page, known):
    return sorted(n for p in swift_passages(page) for n in named_types(p) if n not in known and n not in SYSTEM)


def says_nothing_about_swift(name, page, known):
    """True when a page whose name is not a public type neither says it is not in the package nor names its API."""
    if name in known or "Not in the Swift package yet" in page:
        return False
    return not any(SPAN.search(p) or "```" in p for p in swift_passages(page))


def main():
    known = public_types((ROOT / "public-api.txt").read_text())
    bad = 0
    for readme in sorted(ROOT.glob("components/*/README.md")):
        page = readme.read_text()
        for n in unknown(page, known):
            print(f"{readme.relative_to(ROOT)}: names `{n}` in Swift, which is not a public type in public-api.txt")
            bad += 1
        if says_nothing_about_swift(readme.parent.name, page, known):
            print(f"{readme.relative_to(ROOT)}: `{readme.parent.name}` is not a public type, and the page says neither "
                  '"Not in the Swift package yet" nor "In Swift" with the API it ships under')
            bad += 1
    if bad:
        print('A part the package does not ship says "Not in the Swift package yet" instead.', file=sys.stderr)
        return 1
    print("Component pages: every Swift type they name is in public-api.txt or the system, and every page says how Swift draws its part.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
