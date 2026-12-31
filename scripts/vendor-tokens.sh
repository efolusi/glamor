#!/usr/bin/env bash
# Copies design-tokens' generated Swift values into Sources/Glamor/Generated/GlamorTokens.swift.
# The version is pinned in TOKENS_VERSION. With --check, fails when the copy differs from that version.
#
# With --latest, fails when design-tokens has a newer release tag than TOKENS_VERSION (the release gate runs it, and CI on a release
# pull request; on main CI only warns: Glamor and Meridian pin the same tag, docs/consumers.md step 6).
#
# Usage: scripts/vendor-tokens.sh [--check | --latest]
set -euo pipefail
cd "$(dirname "$0")/.."
TOKENS_VERSION="v0.22.0"
# The commit that tag points at. A moved tag fails here instead of changing the tokens.
TOKENS_COMMIT="d4abc2f5e3f0ceb21b9c51875a1d06a2fcf71945"
URL="https://raw.githubusercontent.com/efolusi/design-tokens/$TOKENS_COMMIT/tokens/native/GlamorTokens.swift"
OUT="Sources/Glamor/Generated/GlamorTokens.swift"

if [ "${1:-}" = "--latest" ]; then
    newest=$(git ls-remote --tags --refs https://github.com/efolusi/design-tokens 'refs/tags/v*' | sed 's#.*refs/tags/##' | grep -v -- '-' | sort -V | tail -1)
    if [ "$newest" != "$TOKENS_VERSION" ]; then
        echo "design-tokens $newest is out; Glamor pins $TOKENS_VERSION. Run scripts/vendor-tokens.sh with the new tag, or say why not." >&2
        exit 1
    fi
    echo "Tokens: $TOKENS_VERSION is the newest design-tokens release."
    exit 0
fi

tagged=$(git ls-remote https://github.com/efolusi/design-tokens "refs/tags/$TOKENS_VERSION^{}" | cut -f1)
if [ "$tagged" != "$TOKENS_COMMIT" ]; then
    echo "design-tokens $TOKENS_VERSION points at ${tagged:-nothing}, not $TOKENS_COMMIT. Check the tag before updating TOKENS_COMMIT." >&2
    exit 1
fi

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl -fsSL "$URL" -o "$tmp"

if [ "${1:-}" = "--check" ]; then
    if ! cmp -s "$tmp" "$OUT"; then
        echo "$OUT is not design-tokens $TOKENS_VERSION. Run scripts/vendor-tokens.sh." >&2
        exit 1
    fi
    echo "Tokens: $OUT matches design-tokens $TOKENS_VERSION."
    exit 0
fi
cp "$tmp" "$OUT"
echo "Tokens: copied design-tokens $TOKENS_VERSION into $OUT."
python3 -I -B scripts/tokens-json.py
