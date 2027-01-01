#!/usr/bin/env python3
"""Checks that a component page names only Swift types the package has.

A page under components/<Name>/README.md tells an app how to draw the part in Swift with a passage that starts
"In Swift". Every type that passage names as code (`TargetCard(target: t)`, `RootView`) must be a public type in
public-api.txt or a system type, so a page never promises a part the package does not ship. A page whose part is
not in the package says "Not in the Swift package yet" and has no "In Swift" passage.

A page whose folder name is not a public type says which: "Not in the Swift package yet", or an "In Swift" passage
that names the API it ships under (`.primaryButton()`, `SegmentedControl`): a code span or block in it must name a
symbol of public-api.txt. A page that says neither fails.

Every guide and page also fails when its code names a Glamor function that public-api.txt does not have: a `with...`
or `g...` function (`withGAnimation(.base) { }`), other than SwiftUI's own (`withAnimation`, `withTransaction`).

Every public view of public-api.txt (a type that conforms to View, to ViewModifier or to a wrapper of an AppKit or UIKit view, in its
declaration or in an extension; a Shape does not count),
and every part named in the table of guidelines/consuming.md, section "What Glamor owns", has a page under its own name, or a row
in the table "Parts without a page of their own" there. A row fails too when its part has a page, or is neither of the two.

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


MEMBER = re.compile(r"\b(?:func|let|var|case|struct|enum|class|protocol|actor|typealias)\s+([A-Za-z_][A-Za-z0-9_]*)")
GLAMOR_FUNC = re.compile(r"(?<![\w.])(with[A-Z][A-Za-z0-9_]*|g[A-Z][A-Za-z0-9_]*)\s*[({]")
SYSTEM_FUNCS = {"withAnimation", "withTransaction"}
IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


def public_names(api_text):
    """Every public type and member name in public-api.txt."""
    names = set()
    for line in api_text.splitlines():
        if line.startswith("#"):
            continue
        names.update(MEMBER.findall(line))
        names.update(n.strip() for m in re.finditer(r"\bcase\s+([^\[(=]+)", line) for n in m.group(1).split(","))
    return names


def code_of(text):
    return SPAN.findall(text) + re.findall(r"```[a-z]*\n(.*?)```", text, re.S)


def private_functions(page, names):
    """The Glamor-style functions a page's code names that public-api.txt does not have."""
    found = {m.group(1) for c in code_of(page) for m in GLAMOR_FUNC.finditer(c)}
    return sorted(n for n in found if n not in names and n not in SYSTEM_FUNCS)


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


def says_nothing_about_swift(name, page, known, names):
    """True when a page whose name is not a public type neither says it is not in the package nor names its API."""
    if name in known or "Not in the Swift package yet" in page:
        return False
    return not any(set(IDENT.findall(c)) & names for p in swift_passages(page) for c in code_of(p))


VIEW_KINDS = {"View", "ViewModifier", "NSViewRepresentable", "UIViewRepresentable", "NSViewControllerRepresentable",
              "UIViewControllerRepresentable"}
DECLARED = re.compile(r"^(?:\S+ :: )?(?:[\w@]+ )*?(?:struct|class|enum|extension) (?:\w+\.)*(\w+)\s*:\s*(.*)$")


def public_views(api_text):
    """The names of the public types of public-api.txt that draw: those whose conformances hold one of VIEW_KINDS."""
    names = set()
    for line in api_text.splitlines():
        line = line.split("  [", 1)[0]
        while (bare := re.sub(r"<[^<>]*>", "", line)) != line:
            line = bare
        m = DECLARED.match(line)
        if m and VIEW_KINDS & {c.strip().rpartition(".")[2] for c in m.group(2).split(" where ")[0].split(",")}:
            names.add(m.group(1))
    return names


OWNED = re.compile(r"^## What Glamor owns\n(.*?)(?=^#|\Z)", re.S | re.M)


def pageless(guide, pages, views=frozenset()):
    """One line per part (of the guide's table, or in `views`) that has neither a page in `pages` nor a row that says where it is
    described, and per row whose part has a page or is not a part."""
    owned = OWNED.search(guide)
    parts = {n for line in owned.group(1).splitlines() if line.startswith("|") for n in re.findall(r"`([A-Z]\w*)`", line)} if owned else set()
    if not parts:
        return ["no part is named in the table of `What Glamor owns`"]
    section = guide.partition("### Parts without a page of their own\n")[2].split("\n#", 1)[0]
    rows = set(re.findall(r"^\| `(\w+)` \|", section, re.M))
    return ([f"`{n}` has no components/{n}/README.md and no row in `Parts without a page of their own`" for n in sorted((parts | views) - pages - rows)]
            + [f"`{n}` has a page, so its row in `Parts without a page of their own` goes" for n in sorted(rows & pages)]
            + [f"`{n}` has a row in `Parts without a page of their own` and is neither a public view nor in the table above it"
               for n in sorted(rows - pages - parts - views)])


def main():
    api = (ROOT / "public-api.txt").read_text()
    known, names = public_types(api), public_names(api)
    bad = 0
    docs = sorted(ROOT.glob("components/*/README.md")) + sorted(ROOT.glob("guidelines/*.md")) + [ROOT / "README.md"]
    for doc in docs:
        for n in private_functions(doc.read_text(), names):
            print(f"{doc.relative_to(ROOT)}: names `{n}` in code, which is not public in public-api.txt")
            bad += 1
    for readme in sorted(ROOT.glob("components/*/README.md")):
        page = readme.read_text()
        for n in unknown(page, known):
            print(f"{readme.relative_to(ROOT)}: names `{n}` in Swift, which is not a public type in public-api.txt")
            bad += 1
        if says_nothing_about_swift(readme.parent.name, page, known, names):
            print(f"{readme.relative_to(ROOT)}: `{readme.parent.name}` is not a public type, and the page says neither "
                  '"Not in the Swift package yet" nor "In Swift" with the API it ships under')
            bad += 1
    for line in pageless((ROOT / "guidelines/consuming.md").read_text(), {p.parent.name for p in ROOT.glob("components/*/README.md")},
                         public_views(api)):
        print(f"guidelines/consuming.md: {line}")
        bad += 1
    if bad:
        print('A part the package does not ship says "Not in the Swift package yet" instead.', file=sys.stderr)
        return 1
    print("Component pages: every Swift type they name is in public-api.txt or the system, and every page says how Swift draws its part.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
