#!/usr/bin/env bash
# Compares the gallery scenes with their stored baselines, or regenerates the baselines.
#
#   scripts/check-snapshots.sh              compare the macOS scenes with Tests/GlamorTests/Baselines (exit 1 on a difference)
#   scripts/check-snapshots.sh --against REF
#                                           render the macOS scenes of REF on this machine and compare this checkout's with them,
#                                           with the same threshold. CI runs it: the stored baselines come from another macOS, whose
#                                           text edges can differ from the runner's. A scene whose stored baseline differs from REF's
#                                           changed on purpose and is not compared here; the release gate compares it.
#   scripts/check-snapshots.sh --record     render the macOS scenes again and write them as the baselines
#   scripts/check-snapshots.sh --ios        compare the iOS scenes, on a simulator
#   scripts/check-snapshots.sh --ios --record
#
# A failed comparison leaves the rendered PNG and a diff PNG (red where pixels differ) in .build/snapshot-failures.
# The threshold, the baselines' size and when to regenerate are written in Tests/GlamorTests/Baselines/README.md.
# The simulator is GLAMOR_SIMULATOR (a name or an id, default: the first available iPhone); it is booted when needed.
set -euo pipefail
cd "$(dirname "$0")/.."

usage() { echo "usage: scripts/check-snapshots.sh [--ios] [--record] | --against REF" >&2; exit 2; }
ios=0
mode=COMPARE
against=""
while [ $# -gt 0 ]; do
    case "$1" in
        --ios) ios=1 ;;
        --record) mode=RECORD ;;
        --against) [ -n "${2:-}" ] || usage; against=$2; shift ;;
        *) usage ;;
    esac
    shift
done

if [ -n "$against" ]; then
    { [ "$ios" = 0 ] && [ "$mode" = COMPARE ]; } || usage
    base=$(git rev-parse --verify --quiet "$against^{commit}") || { echo "snapshots: no commit $against" >&2; exit 2; }
    if git diff --quiet "$base" -- Sources Tests Package.swift; then
        echo "snapshots: no Swift source, test or baseline differs from ${base:0:8}, so there is nothing to render"
        exit 0
    fi
    work=$(mktemp -d)
    trap 'git worktree remove --force "$work/base" >/dev/null 2>&1; rm -rf "$work"' EXIT
    git worktree add --quiet --detach "$work/base" "$base"
    pictures="$work/base/Tests/GlamorTests/Baselines"
    # Only what the base renders now may be compared: without its stored pictures a run that recorded nothing shows.
    rm -f "$pictures"/mac-*.png
    echo "snapshots: rendering the scenes of ${base:0:8}"
    (cd "$work/base" && env -u GLAMOR_SNAPSHOT_DIR GLAMOR_SNAPSHOT_RECORD=1 swift test --filter SnapshotTests)
    ls "$pictures"/mac-*.png >/dev/null 2>&1 || { echo "snapshots: ${base:0:8} rendered no scene" >&2; exit 1; }
    while IFS= read -r changed; do
        rm -f "$pictures/$(basename "$changed")"
    done < <(git diff --name-only "$base" -- 'Tests/GlamorTests/Baselines/mac-*.png')
    echo "snapshots: comparing this checkout with them"
    env GLAMOR_SNAPSHOT_COMPARE=1 GLAMOR_SNAPSHOT_BASELINES="$pictures" swift test --filter SnapshotTests 2>&1 | tee "$work/log"
    # A skipped test exits 0 too: every scene prints one line, compared or changed on purpose. Count both, so a run that compared
    # few scenes or none says so.
    scenes=$(grep -c '^snapshot mac-' "$work/log" || true)
    skipped=$(grep -c '^snapshot mac-.*: not compared' "$work/log" || true)
    [ "$scenes" -gt 0 ] || { echo "snapshots: no scene was compared" >&2; exit 1; }
    echo "snapshots: $((scenes - skipped)) of $scenes scenes compared, $skipped not compared"
    if [ "$skipped" -gt 0 ]; then
        echo "::warning::$skipped of $scenes snapshot scenes were not compared: their stored baselines are new or changed. The release gate compares them."
    fi
    exit 0
fi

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
