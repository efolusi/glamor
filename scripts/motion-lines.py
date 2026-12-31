#!/usr/bin/env python3
"""Checks the `Motion:` line of a component page against the motion tokens its Swift view uses.

A page under components/<Name>/README.md says what moves in one line (guidelines/overview.md › Motion):
`Motion: <moment> → <token> (<what moves>)`. Its views are the package's type <Name>, every package type the line names in
bold (**CopyButton**), and the helper types whose names start with one of those (`SkeletonShimmer`). It fails when:
- the views move with a token the line does not name, or the line says "none";
- the line names a motion-fast, motion-base, motion-slow, motion-modal or motion-progress its views do not use. When the app moves the
  part and the view stands still, the line says "the app";
- the line names a token that tokens.json does not have;
- a view moves with a token and no page's line covers it.
A page that says "Not in the Swift package yet" has no view of its own: only the views it names in bold are read.

Usage: scripts/motion-lines.py    # exit 1 and one line per problem
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = ROOT / "Sources/Glamor"

# How the views name a token, and its name in the pages.
USES = [
    (re.compile(r"\b(?:gAnimation|withGAnimation)\(\.(fast|base|slow|modal|progress)\b"), lambda m: "motion-" + m.group(1)),
    (re.compile(r"\bG\.Motion\.(confirmHold|noticeHold|skeletonPeriod)\b"),
     lambda m: {"confirmHold": "hold-confirm", "noticeHold": "hold-notice", "skeletonPeriod": "dur-loop-slow"}[m.group(1)]),
]
MOVES = {"motion-fast", "motion-base", "motion-slow", "motion-modal", "motion-progress"}
TOKEN = re.compile(r"\b(?:motion|delay|hold|guard|dur)-[a-z]+(?:-[a-z]+)*\b")
LINE = re.compile(r"\bMotion: .*")
BOLD = re.compile(r"\*\*([A-Z]\w*)\*\*")
TYPE = re.compile(r"\b(?:struct|class|enum|extension)\s+([A-Z]\w*)[^{\n]*\{")


def without_comments(text):
    return re.sub(r"(?m)(^|\s)//.*$", "", text)


def bodies(files):
    """{type name: the text of its declarations and extensions} over the Swift files."""
    out = {}
    for text in files:
        text = without_comments(text)
        for m in TYPE.finditer(text):
            depth, i = 1, m.end()
            while i < len(text) and depth:
                depth += {"{": 1, "}": -1}.get(text[i], 0)
                i += 1
            out[m.group(1)] = out.get(m.group(1), "") + text[m.end():i]
    return out


def used(body):
    return {name(m) for pattern, name in USES for m in pattern.finditer(body)}


def views(names, types):
    """The types in `names`, with the helper types their bodies name that start with the same name."""
    out, todo = set(), [n for n in names if n in types]
    while todo:
        n = todo.pop()
        if n in out:
            continue
        out.add(n)
        todo += [h for h in types if h != n and h.startswith(n) and re.search(r"\b%s\b" % h, types[n])]
    return out


def problems(pages, files, tokens):
    """One line per problem. `pages` is {card name: its README}, `files` the Swift sources, `tokens` the known names."""
    types = bodies(files)
    found, covered = [], set()
    for card, page in sorted(pages.items()):
        line = " ".join(LINE.findall(page))
        if not line:
            continue
        own = [] if "Not in the Swift package yet" in page else [card]
        shown = views(own + BOLD.findall(line), types)
        covered |= shown
        moves = set().union(*[used(types[t]) for t in shown])
        said = set(TOKEN.findall(line))
        for t in sorted(said - tokens):
            found.append("%s: the Motion line names `%s`, which is not a token" % (card, t))
        for t in sorted(moves - said):
            found.append("%s: the view moves with %s, the Motion line does not say so" % (card, t))
        if own and card in types and "the app" not in line:
            # motion-base, motion-slow and motion-modal become the motion-fast fade with Reduce Motion, so a line may name it for that.
            fallback = {"motion-fast"} if moves & {"motion-base", "motion-slow", "motion-modal"} else set()
            for t in sorted((said & MOVES) - moves - fallback):
                found.append("%s: the Motion line names %s, the view does not use it" % (card, t))
    for name, body in sorted(types.items()):
        # Extensions of View and G hold the token functions themselves.
        if used(body) and name not in covered and name not in ("View", "G"):
            found.append("%s: the view moves with %s and no card's Motion line covers it" % (name, ", ".join(sorted(used(body)))))
    return found


def main():
    tokens = {t["name"] for t in json.loads((ROOT / "tokens.json").read_text(encoding="utf-8"))["motion"]["tokens"]}
    pages = {p.parent.name: p.read_text(encoding="utf-8") for p in ROOT.glob("components/*/README.md")}
    found = problems(pages, [p.read_text(encoding="utf-8") for p in sorted(SOURCES.rglob("*.swift"))], tokens)
    for f in found:
        print(f)
    if found:
        return 1
    print("Motion lines: every card's Motion line names the tokens its Swift view uses.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
