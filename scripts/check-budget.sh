#!/usr/bin/env bash
# Checks the size budgets: the built library and the web bundle stay under a written limit.
#
#   library      the sum of the sizes of every *.o file in .build/release/Glamor.build, after
#                `swift build -c release` (macOS arm64, SwiftPM's native build system). That directory holds the
#                object files of the Glamor module alone: one per Swift file, plus resource_bundle_accessor.swift.o.
#                The Gallery and the tests build into their own directories and are not counted. No .a file is read:
#                the 6.3.3 toolchain writes none for an automatic library product.
#   web bundle   components/bundle.js
#
# A limit is the size measured on 2026-11-29 plus 20%, rounded up to two significant digits:
#   library      7,361,160 bytes in 62 objects (Swift 6.4.2, built with --build-system native)  ->  8,900,000 (arm64)
#   library      8,964,200 bytes in 72 objects on macos-26, 2026-12-29 (CI run 52410067408, after the verdict pill and the switch) -> 11,000,000 (arm64)
#   library      9,062,832 bytes on macos-26-intel, 2026-12-28 (CI run 52321425340)               -> 11,000,000 (x86_64)
#   library     11,010,144 bytes in 84 objects on macos-26-intel, 2027-01-02 (CI run 53078460608, after the verdict pill, the detail
#                panel, the table readout, the fold chip, the back link, the decision and parent chains, the explain box, the live
#                switch and the check list) -> 14,000,000 (x86_64)
#                x86_64 object files are larger, so the limit is picked by `uname -m`; any other machine is refused.
#   web bundle      56,675 bytes                                                                ->     69,000
# CI's Swift 6.3.3 can give another sum; the first CI line is the number to compare with. Past a limit: find what
# grew. Raise a limit only with the reason in CHANGELOG.md, in the same change.
# Build with `swift build -c release --build-system native`, as checks.yml does. The script reads
# .build/release/Glamor.build, a directory only the native build system writes: Swift 6.3.3 (CI) defaults to native, but
# Swift 6.4 defaults to swiftbuild and writes no such directory, so a plain `swift build -c release` would break this check
# silently after a toolchain change.
#
# Usage: scripts/check-budget.sh [--no-library] [objects-directory]
set -euo pipefail
cd "$(dirname "$0")/.."

case "$(uname -m)" in
    arm64) LIBRARY_LIMIT=11000000 ;;
    x86_64) LIBRARY_LIMIT=14000000 ;;
    *) echo "check-budget: no library limit for machine $(uname -m)" >&2; exit 2 ;;
esac
BUNDLE_LIMIT=69000

check_library=1
if [[ "${1:-}" == "--no-library" ]]; then
    check_library=0
    shift
fi
OBJECTS="${1:-.build/release/Glamor.build}"

failed=0
# report NAME SIZE LIMIT DETAIL
report() {
    local name=$1 size=$2 limit=$3 detail=$4
    if (( size > limit )); then
        echo "$name: $size bytes, limit $limit, $detail: over the limit" >&2
        failed=1
    else
        echo "$name: $size bytes, limit $limit, $detail."
    fi
}

if (( check_library )); then
    files=()
    if [[ -d "$OBJECTS" ]]; then
        while IFS= read -r f; do files+=("$f"); done < <(find "$OBJECTS" -name '*.o')
    fi
    if (( ${#files[@]} == 0 )); then
        echo "library: no object files in $OBJECTS (build first: swift build -c release --build-system native)" >&2
        failed=1
    else
        report "library" "$(cat "${files[@]}" | wc -c | tr -d ' ')" "$LIBRARY_LIMIT" "${#files[@]} object files in $OBJECTS"
    fi
fi

report "web bundle" "$(wc -c < components/bundle.js | tr -d ' ')" "$BUNDLE_LIMIT" "components/bundle.js"
exit "$failed"
