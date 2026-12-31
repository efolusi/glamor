#!/usr/bin/env python3
"""Writes the values of tokens.json, the tokens the HTML preview cards read, from the Swift tokens.

An entry of tokens.json is written by hand except for its value. Its `from` names the Swift token it shows
(`G.window`, `G.Space.s8`), and this script writes the value that token has: it reads `enum G` in
Sources/Glamor/macOS/Tokens.swift and Sources/Glamor/Motion/Motion.swift (then Sources/Glamor/iOS/Tokens+iOS.swift for a name only iOS has)
and the vendored Sources/Glamor/Generated/GlamorTokens.swift. A `from` with words between two tokens keeps the words
("G.Resize.sidebar.min to G.Resize.sidebar.max").

An entry with no `from` is a value only the cards have (LOCAL below: a demo app's tints, logo and terminal, CSS curves, the
system's iOS text sizes). Any other entry without one fails, so a shared value is never typed here.

Usage: scripts/tokens-json.py            # write tokens.json
       scripts/tokens-json.py --check    # exit 1 and one line per entry that differs
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TOKENS = "tokens.json"
VENDORED = "Sources/Glamor/Generated/GlamorTokens.swift"
# The first file that declares a name wins.
SWIFT = ["Sources/Glamor/macOS/Tokens.swift", "Sources/Glamor/Motion/Motion.swift", "Sources/Glamor/iOS/Tokens+iOS.swift"]

# The entries the cards own: no Swift token holds them.
LOCAL = re.compile(r"(tint|logo|term|ansi|ios|ease)-.+|radius-full")

PATH = re.compile(r"\bG(?:\.[A-Za-z_]\w*)+")
NUMBER = re.compile(r"-?\d+(?:\.\d+)?$")
WEIGHTS = {"regular": 400, "medium": 500, "semibold": 600, "bold": 700}


class Unknown(Exception):
    pass


def declarations(text):
    """{"Space.s8": "8"} for every `static let` in `enum G` or an extension of it: the path inside G and its expression."""
    found, stack = {}, []
    for line in text.splitlines():
        line = re.sub(r"(^|\s)//.*", "", line)
        m = re.search(r"\bstatic let (\w+)\s*(?::[^=]+)?=\s*(.+?)\s*$", line)
        if m and stack and stack[0] == "G" and None not in stack:
            found[".".join(stack[1:] + [m.group(1)])] = m.group(2)
        scope = re.search(r"\b(?:enum|extension) (\w+)[^{]*\{", line)
        for c in line:
            if c == "{":
                stack.append(scope.group(1) if scope else None)
                scope = None
            elif c == "}" and stack:
                stack.pop()
    return found


def vendored(text):
    """{"Color.accent": {...}, "Length.space2": 8.0} from GlamorTokens.swift."""
    out = {}
    group = None
    for line in text.splitlines():
        m = re.match(r"\s*public enum (\w+) \{", line)
        if m:
            group = m.group(1)
        m = re.match(r"\s*public static let (\w+)(?:: Double)? = (.+)$", line)
        if not m:
            continue
        name, value = "%s.%s" % (group, m.group(1)), m.group(2)
        if NUMBER.match(value):
            out[name] = float(value)
        elif value.startswith("ColorPair("):
            pair = {k: tuple(float(x) for x in v.split(",")) for k, v in re.findall(r"(\w+): RGBA\(([^)]*)\)", value)}
            pair.setdefault("increasedLight", pair["light"])
            pair.setdefault("increasedDark", pair["dark"])
            out[name] = pair
    return out


class Swift:
    """The Swift tokens, by path."""

    def __init__(self, sources, generated):
        self.generated = vendored(generated)
        self.names = {}
        for text in sources:
            for name, expression in declarations(text).items():
                self.names.setdefault(name, expression)

    def value(self, path):
        """The value of a path inside G ("Space.s8", "Resize.sidebar.min")."""
        if path in self.names:
            return self.evaluate(self.names[path])
        parent, _, member = path.rpartition(".")
        if parent in self.names:
            whole = self.evaluate(self.names[parent])
            if isinstance(whole, dict) and member in whole:
                return whole[member]
        raise Unknown("G.%s is not a token" % path)

    def evaluate(self, e):
        e = e.strip()
        if NUMBER.match(e):
            return float(e)
        m = re.match(r"(?:GlamorTokens\.)?(Length|Number|Duration)\.\w+$", e) or re.match(r"S\.\w+$", e)
        if m:
            return self.shared(e.replace("GlamorTokens.", "").replace("S.", "Length.") if e.startswith("S.") else e.replace("GlamorTokens.", ""))
        m = re.match(r"Color\(T\.(\w+)(, increased: false)?\)$", e)
        if m:
            pair = dict(self.shared("Color." + m.group(1)))
            if m.group(2):
                pair["increasedLight"], pair["increasedDark"] = pair["light"], pair["dark"]
            return pair
        m = re.match(r"CGFloat\((.+)\)$", e) or re.match(r"\.seconds\((.+)\)$", e) or re.match(r"\.(?:easeOut|spring|linear)\(duration: ([\w.]+)", e)
        if m:
            return self.evaluate(m.group(1))
        m = re.match(r"SwiftUI\.Font\.system\(size: ([\w.]+)(?:, weight: \.(\w+))?", e)
        if m:
            return {"size": self.evaluate(m.group(1)), "weight": WEIGHTS[m.group(2) or "regular"]}
        m = re.match(r"ShadowStyle\(color: \.black\.opacity\(([\d.]+)\), radius: ([\d.]+), y: ([\d.]+)\)$", e)
        if m:
            return dict(zip(("opacity", "radius", "y"), map(float, m.groups())))
        m = re.match(r"ResizeArea\(key: \"\w+\", min: (\d+), ideal: (\d+), max: (\d+)\)$", e)
        if m:
            return dict(zip(("min", "ideal", "max"), map(float, m.groups())))
        if re.match(r"(?:G\.)?[A-Z]\w*\.\w+$", e):
            return self.value(re.sub(r"^G\.", "", e))
        raise Unknown("cannot read the Swift value `%s`" % e)

    def shared(self, name):
        if name not in self.generated:
            raise Unknown("GlamorTokens.%s is not in %s" % (name, VENDORED))
        return self.generated[name]


def number(v):
    return "%g" % v


def hexed(rgba, alpha=None):
    r, g, b, a = rgba
    a = a if alpha is None else alpha
    parts = [r, g, b] + ([a] if a < 1 else [])
    return "#" + "".join("%02x" % round(p * 255) for p in parts)


def written(family, entry, swift):
    """The fields the Swift token gives an entry. A field that is None must not be there."""
    source = entry["from"]
    paths = PATH.findall(source)
    if not paths:
        raise Unknown("`from` names no G token: %s" % source)
    values = [swift.value(p[2:]) for p in paths]
    first = values[0]
    if family == "type":
        return {"fontSize": number(first["size"]) + "px", "fontWeight": first["weight"]}
    if family == "color":
        value = {"light": hexed(first["light"]), "dark": hexed(first["dark"])}
        high = {"light": hexed(first["increasedLight"]), "dark": hexed(first["increasedDark"])}
        return {"value": value, "increased": high if high != value else None}
    if family == "shadow":
        if len(values) == 3:   # focus-ring: a colour, its opacity and the line's width
            color, opacity, line = values
            return {"value": {t: "inset 0 0 0 %spx %s" % (number(line), hexed(color[t], opacity)) for t in ("light", "dark")}}
        # SwiftUI's shadow radius is half the CSS blur.
        return {"value": "0 %spx %spx %s" % (number(first["y"]), number(first["radius"] * 2), hexed((0, 0, 0, first["opacity"])))}
    if any(not isinstance(v, float) for v in values):
        raise Unknown("%s is not a number" % source)
    if family == "opacity" or paths[0].startswith("G.Motion.enterScale"):
        return {"value": number(first)}
    if family == "motion" and not paths[0].startswith("G.Motion.shift"):
        ms = round(first * 1000)
        return {"value": "%ds" % (ms // 1000) if ms % 1000 == 0 else "%dms" % ms}
    if source == "G.Radius.tile":
        return {"value": "%s%%" % number(first * 100)}
    lengths = iter(values)
    return {"value": PATH.sub(lambda _: number(next(lengths)) + "px", source)}


def entries(tokens):
    """(family, entry) for every token of tokens.json."""
    for family, block in tokens.items():
        if not isinstance(block, dict):
            continue
        for entry in block.get("tokens", []):
            yield family, entry
        for group in block.get("groups", []):
            for entry in group["styles"]:
                yield family, entry


def sync(tokens, swift):
    """Writes the values into `tokens`. Returns (what changed, what is wrong), one line each."""
    changed, wrong = [], []
    for family, entry in entries(tokens):
        name = entry["name"]
        if "from" not in entry:
            if not LOCAL.fullmatch(name):
                wrong.append("%s: no `from`, so nothing keeps its value true: name the Swift token it shows" % name)
            continue
        try:
            fields = written(family, entry, swift)
        except Unknown as e:
            wrong.append("%s: %s" % (name, e))
            continue
        for field, value in fields.items():
            if entry.get(field) != value:
                changed.append("%s: %s is %s, Swift has %s" % (name, field, json.dumps(entry.get(field)), json.dumps(value)))
                if value is None:
                    del entry[field]
                else:
                    entry[field] = value
    return changed, wrong


def main(argv):
    if argv[1:] not in ([], ["--check"]):
        sys.exit("usage: scripts/tokens-json.py [--check]")
    read = lambda p: (ROOT / p).read_text(encoding="utf-8")
    tokens = json.loads(read(TOKENS))
    changed, wrong = sync(tokens, Swift([read(p) for p in SWIFT], read(VENDORED)))
    for line in wrong + (changed if argv[1:] else []):
        print("%s: %s" % (TOKENS, line))
    if wrong:
        sys.exit(1)
    if argv[1:]:
        if changed:
            sys.exit("%s differs from the Swift tokens: run scripts/tokens-json.py" % TOKENS)
        print("Tokens: every value of %s is the Swift token's." % TOKENS)
        return
    (ROOT / TOKENS).write_text(json.dumps(tokens, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("Tokens: wrote %s (%d values changed)." % (TOKENS, len(changed)))


if __name__ == "__main__":
    main(sys.argv)
