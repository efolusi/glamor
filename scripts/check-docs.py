#!/usr/bin/env python3
"""Checks the text of the repository for a public reader.

It fails on:
- a private tracking ID (GL, RV, DT or SB followed by two to four digits) in any text file outside build/ and .git/;
- the old token namespaces `K.` and `MK.` in Markdown, CSS and TypeScript files (the namespace is `G`);
- a component folder without preview.html, or whose README.md has no `**Scope:**` line;
- a folder that ARCHITECTURE.md's layout does not name: each top-level folder, each folder of Sources/ and Tests/,
  and each folder of Sources/Glamor/ (a folder counts as named when the layout names it or a path inside it).

Usage: scripts/check-docs.py [root]   (root defaults to the repository)
Exit: 0 clean, 1 a problem was found.
"""
import pathlib
import re
import sys

ROW_ID = re.compile(r"\b(?:GL|RV|DT|SB)\d{2,4}\b")
OLD_NAMESPACE = re.compile(r"(?<![⌘\w])M?K\.(?=[\w*])")
NAMESPACE_FILES = {".md", ".css", ".ts"}
SKIP_DIRS = {".git", "build", ".build", ".swiftpm"}
TEXT_FILES = {".md", ".swift", ".py", ".sh", ".yml", ".yaml", ".json", ".html", ".css", ".js", ".ts", ".txt", ".strings", ".xcstrings"}


def text_files(root):
    for p in sorted(root.rglob("*")):
        rel = p.relative_to(root)
        if any(part in SKIP_DIRS for part in rel.parts) or not p.is_file() or p.suffix not in TEXT_FILES:
            continue
        yield p, rel.as_posix()


def problems(root):
    root = pathlib.Path(root)
    found = []
    for path, rel in text_files(root):
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        for n, line in enumerate(text.splitlines(), 1):
            if ROW_ID.search(line):
                found.append(f"{rel}:{n}: private row ID: {ROW_ID.search(line).group(0)}")
            if path.suffix in NAMESPACE_FILES and OLD_NAMESPACE.search(line):
                found.append(f"{rel}:{n}: old token namespace (use G.): {line.strip()[:80]}")
    components = root / "components"
    if components.is_dir():
        for card in sorted(p for p in components.iterdir() if p.is_dir()):
            readme = card / "README.md"
            if not (card / "preview.html").is_file():
                found.append(f"components/{card.name}: no preview.html")
            if readme.is_file() and not re.search(r"^\*\*Scope:\*\* ", readme.read_text(encoding="utf-8"), re.M):
                found.append(f"components/{card.name}/README.md: no **Scope:** line")
    found += layout_problems(root)
    found += pin_problems(root)
    return found


def layout_problems(root):
    arch = root / "ARCHITECTURE.md"
    if not arch.is_file():
        return []
    named = set(re.findall(r"`([\w.][\w./+-]*/)`", arch.read_text(encoding="utf-8")))
    folders = [p for p in root.iterdir() if p.is_dir() and p.name not in SKIP_DIRS and (p.name == ".github" or not p.name.startswith("."))]
    for parent in ("Sources", "Tests", "Sources/Glamor"):
        if (root / parent).is_dir():
            folders += [p for p in (root / parent).iterdir() if p.is_dir()]
    out = []
    for folder in sorted(folders, key=lambda p: p.relative_to(root).as_posix()):
        rel = folder.relative_to(root).as_posix() + "/"
        if not any(n.startswith(rel) for n in named):
            out.append(f"ARCHITECTURE.md: the layout does not name `{rel}` (a folder of the repository)")
    return out


def pin_problems(root):
    """Every `exact: "x.y.z"` in the README and the guides is the newest version CHANGELOG.md names."""
    changelog = root / "CHANGELOG.md"
    newest = re.search(r"^## v(\d+\.\d+\.\d+)", changelog.read_text(encoding="utf-8"), re.M) if changelog.is_file() else None
    if not newest:
        return []
    found = []
    for path in [root / "README.md", *sorted((root / "guidelines").glob("*.md"))]:
        if not path.is_file():
            continue
        for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for pin in re.findall(r'exact: "(\d+\.\d+\.\d+)"', line):
                if pin != newest[1]:
                    found.append(f"{path.relative_to(root)}:{n}: pins {pin}, the newest version in CHANGELOG.md is {newest[1]}")
    return found


def main():
    root = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent.parent
    found = problems(root)
    for f in found:
        print(f)
    print(f"check-docs: {'FAIL' if found else 'PASS'} ({len(found)} problems)")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
