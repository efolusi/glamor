#!/usr/bin/env python3
"""Checks the web side: the preview cards, components/bundle.js, bundle.css, index.d.ts and design-system.json. No install, no browser.

The one list of web components is `var api = { ... }` at the end of components/bundle.js: what a card can draw. Two other
places repeat it, and this script writes them: the `@ds-bundle` comment on the first line of bundle.js, and the `Glamor` block of
`Window` in index.d.ts. It fails when:
- one of the two differs from `api` (run it with --write);
- a component has no `export declare function` in index.d.ts, or index.d.ts declares one `api` does not have;
- a card draws a component that `api` does not have (`h(G.Name`): the card would be blank;
- bundle.css reads a variable that neither tokens.json nor the web side sets;
- design-system.json names another namespace than bundle.js, another library version than scripts/design-preview.py loads, or
  an asset file that is not there.
A card's folder is not in the list: a card may draw a screen, or a Swift part the web has no component for.

Usage: scripts/check-web.py            # exit 1 and one line per problem
       scripts/check-web.py --write    # write the two copies of the list first
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

API = re.compile(r"\n  var api = \{\n(.*?)\n  \};", re.S)
HEADER = re.compile(r"\A/\* @ds-bundle: (\{.*?\}) \*/")
WINDOW = re.compile(r"(\n    Glamor: \{\n)(.*?)(\n    \};)", re.S)
DECLARED = re.compile(r"^export declare function (\w+)\(", re.M)
DRAWN = re.compile(r"\bh\(\s*G\.(\w+)")
# A family of tokens.json that is not one CSS variable per token.
FONTS = "type"


def api_rows(js):
    """The names of `api`, one list per source line, so the copy in index.d.ts keeps the grouping."""
    m = API.search(js)
    if not m:
        raise SystemExit("components/bundle.js: no `var api = { ... };`")
    return [re.findall(r"(\w+): \w+", line) for line in m.group(1).splitlines()]


def header(js, names):
    """bundle.js with its first line's component list written from `names`."""
    m = HEADER.search(js)
    if not m:
        raise SystemExit("components/bundle.js: the first line is not an @ds-bundle comment")
    data = json.loads(m.group(1))
    data["components"] = [{"name": n} for n in names]
    return "/* @ds-bundle: %s */%s" % (json.dumps(data, separators=(",", ":")), js[m.end():])


def window(types, rows):
    """index.d.ts with its `Window.Glamor` block written from `rows`."""
    if not WINDOW.search(types):
        raise SystemExit("components/index.d.ts: no `Glamor: { ... };` in Window")
    body = "\n".join("      " + " ".join("%s: typeof %s;" % (n, n) for n in row) for row in rows)
    return WINDOW.sub(lambda m: m.group(1) + body + m.group(3), types, count=1)


def css_variables(tokens):
    names = {t["name"] for family, block in tokens.items() if isinstance(block, dict) and family != FONTS for t in block.get("tokens", [])}
    return names | {"font-" + k for k in tokens[FONTS]["families"]}


def problems(js, types, css, cards, tokens, system, preview, asset_exists):
    """One line per problem. `cards` is {card: its preview.html}; `asset_exists(group, name)` says whether a file is there."""
    rows = api_rows(js)
    names = [n for row in rows for n in row]
    found = []
    if header(js, names) != js:
        found.append("components/bundle.js: the @ds-bundle line differs from `api`: run scripts/check-web.py --write")
    if window(types, rows) != types:
        found.append("components/index.d.ts: Window.Glamor differs from `api` in bundle.js: run scripts/check-web.py --write")
    declared = set(DECLARED.findall(types))
    for n in sorted(set(names) - declared):
        found.append("components/index.d.ts: no `export declare function %s`" % n)
    for n in sorted(declared - set(names)):
        found.append("components/index.d.ts: declares %s, which bundle.js does not have" % n)
    for card, page in sorted(cards.items()):
        for n in sorted(set(DRAWN.findall(page)) - set(names)):
            found.append("components/%s/preview.html: draws G.%s, which bundle.js does not have" % (card, n))
    known = css_variables(tokens) | set(re.findall(r"(?<![\w-])--([\w-]+)\s*:", css)) | set(re.findall(r"'--([\w-]+)'\s*:", js))
    for n in sorted(set(re.findall(r"var\(--([\w-]+)\)", css)) - known):
        found.append("components/bundle.css: reads --%s, which nothing sets" % n)
    if system.get("namespace") != json.loads(HEADER.search(js).group(1))["namespace"]:
        found.append("design-system.json: the namespace is not the one in bundle.js")
    for lib in system.get("libraries", []):
        if "/npm/%s@%s/" % (lib["name"], lib["version"]) not in preview:
            found.append("design-system.json: %s %s is not the version scripts/design-preview.py loads" % (lib["name"], lib["version"]))
    for group in system.get("assetGroups", {}).values():
        for name in group["files"]:
            if not asset_exists(group["name"], name):
                found.append("design-system.json: assets/%s/%s is not there" % (group["name"], name))
    return found


def main(argv):
    if argv[1:] not in ([], ["--write"]):
        sys.exit("usage: scripts/check-web.py [--write]")
    read = lambda p: (ROOT / p).read_text(encoding="utf-8")
    js, types = read("components/bundle.js"), read("components/index.d.ts")
    if argv[1:]:
        rows = api_rows(js)
        js, types = header(js, [n for row in rows for n in row]), window(types, rows)
        (ROOT / "components/bundle.js").write_text(js, encoding="utf-8")
        (ROOT / "components/index.d.ts").write_text(types, encoding="utf-8")
    cards = {p.parent.name: p.read_text(encoding="utf-8") for p in ROOT.glob("components/*/preview.html")}
    found = problems(js, types, read("components/bundle.css"), cards, json.loads(read("tokens.json")),
                     json.loads(read("design-system.json")), read("scripts/design-preview.py"),
                     lambda group, name: (ROOT / "assets" / group / name).is_file())
    for f in found:
        print(f)
    if found:
        return 1
    print("Web: %d components, one list; every card draws from it, and design-system.json matches." % sum(map(len, api_rows(js))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
