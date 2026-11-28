#!/usr/bin/env bash
# Checks the public API of Glamor against public-api.txt (GL82).
#
# Two checks:
#   1. public-api.txt matches Sources/Glamor (scripts/public-api.py --check). A renamed, removed or changed public
#      symbol fails here until the file is regenerated.
#   2. When public-api.txt differs from BASE, CHANGELOG.md differs from BASE too. A public change without a changelog
#      entry fails here.
#
# BASE is the first argument: a ref the change is measured against. Locally it is origin/main (the default). In CI on a
# pull request the checkout is the merge commit, so BASE is HEAD^1, the tip of the target branch.
#
# Usage: scripts/check-api.sh [BASE]
set -euo pipefail
cd "$(dirname "$0")/.."
BASE="${1:-origin/main}"

python3 -I scripts/public-api.py --check

changed=$(git diff --name-only "$BASE" -- public-api.txt CHANGELOG.md)
if grep -qx 'public-api.txt' <<<"$changed" && ! grep -qx 'CHANGELOG.md' <<<"$changed"; then
    echo "public-api.txt changed against $BASE but CHANGELOG.md did not: add the entry for the API change." >&2
    exit 1
fi
echo "Public API: the file matches the code, and any change against $BASE is in CHANGELOG.md."
