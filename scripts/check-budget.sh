#!/usr/bin/env bash
# Checks the size budgets (GL85): the built library and the web bundle stay under a written limit.
#
#   library      .build/release/libGlamor.a (swift build -c release --product Glamor, macOS arm64)
#   web bundle   components/bundle.js
#
# A limit is the size measured on 2026-11-29 plus 20%, rounded up to two significant digits:
#   library      3,967,064 bytes (Swift 6.4.2, the same bytes on two clean builds)  ->  4,800,000
#   web bundle      56,675 bytes                                                    ->     69,000
# Past a limit: find what grew. Raise the limit only with the reason in CHANGELOG.md, in the same change.
#
# Usage: scripts/check-budget.sh [--no-library] [path/to/libGlamor.a]
set -euo pipefail
cd "$(dirname "$0")/.."

LIBRARY_LIMIT=4800000
BUNDLE_LIMIT=69000

check_library=1
if [[ "${1:-}" == "--no-library" ]]; then
    check_library=0
    shift
fi
LIBRARY="${1:-.build/release/libGlamor.a}"

failed=0
# measure NAME FILE LIMIT
measure() {
    local name=$1 file=$2 limit=$3 size
    if [[ ! -f "$file" ]]; then
        echo "$name: $file does not exist (build it first: swift build -c release --product Glamor)" >&2
        failed=1
        return
    fi
    size=$(wc -c < "$file" | tr -d ' ')
    if (( size > limit )); then
        echo "$name: $size bytes is over the limit of $limit ($file)" >&2
        failed=1
    else
        echo "$name: $size bytes, limit $limit."
    fi
}

(( check_library )) && measure "library" "$LIBRARY" "$LIBRARY_LIMIT"
measure "web bundle" components/bundle.js "$BUNDLE_LIMIT"
exit "$failed"
