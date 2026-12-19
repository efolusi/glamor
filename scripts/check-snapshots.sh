#!/usr/bin/env bash
# Compares the gallery scenes with their stored baselines, or regenerates the baselines (GL83).
#
#   scripts/check-snapshots.sh              compare the macOS scenes with Tests/GlamorTests/Baselines (exit 1 on a difference)
#   scripts/check-snapshots.sh --record     render the macOS scenes again and write them as the baselines
#   scripts/check-snapshots.sh --ios        compare the iOS scenes, on a simulator
#   scripts/check-snapshots.sh --ios --record
#
# A failed comparison leaves the rendered PNG and a diff PNG (red where pixels differ) in .build/snapshot-failures.
# The threshold, the baselines' size and when to regenerate are written in Tests/GlamorTests/Baselines/README.md.
# The simulator is GLAMOR_SIMULATOR (a name or an id, default: the first available iPhone); it is booted when needed.
set -euo pipefail
cd "$(dirname "$0")/.."

ios=0
mode=COMPARE
for arg in "$@"; do
    case "$arg" in
        --ios) ios=1 ;;
        --record) mode=RECORD ;;
        *) echo "usage: scripts/check-snapshots.sh [--ios] [--record]" >&2; exit 2 ;;
    esac
done

if (( ios == 0 )); then
    env GLAMOR_SNAPSHOT_$mode=1 swift test --filter 'SnapshotTests|SnapshotBaselineTests'
    exit
fi

device="${GLAMOR_SIMULATOR:-}"
if [[ -z "$device" ]]; then
    device=$(xcrun simctl list devices available | grep -m1 'iPhone' | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
fi
[[ -n "$device" ]] || { echo "no iPhone simulator is available" >&2; exit 1; }
xcrun simctl bootstatus "$device" -b >/dev/null
# xcodebuild passes TEST_RUNNER_<name> to the test process as <name>. The tests skip themselves when no switch reaches them and
# the run still exits 0, so the script reads the result: the four iOS scenes (two modes, two widths) must have run.
log=$(mktemp)
trap 'rm -f "$log"' EXIT
env TEST_RUNNER_GLAMOR_SNAPSHOT_$mode=1 \
    xcodebuild test -scheme Glamor-Package -destination "id=$device" -only-testing:GlamorTests/SnapshotTestsIOS 2>&1 | tee "$log"
if ! grep -q 'gallery(dark:width:)" with 4 test cases passed\|gallery(dark:width:) with 4 test cases passed' "$log"; then
    echo "the four iOS snapshot cases did not all run and pass: a skipped test is not a pass" >&2
    exit 1
fi
