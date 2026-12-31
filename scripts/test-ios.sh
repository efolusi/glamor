#!/usr/bin/env bash
# Runs the iOS-only tests (Tests/GlamorTests/*+iOS.swift) on an iOS simulator. Until now CI and the gate only compiled them.
#
# The simulator is the first available iPhone of the newest iOS runtime, or the one named in GLAMOR_IOS_SIMULATOR (a device name or a UDID).
# When this Mac has no iOS simulator the script REFUSES: it prints the reason on stderr and exits 2, it never skips and never reports PASS.
# It also exits 1 when a test failed, or when the run did not execute the iOS suites (a green run of zero tests is not a pass).
# It shuts the simulator down afterwards only when it was shut down before, by its id, and kills no process.
#
# Exit 0: the iOS tests ran and passed. Exit 1: a test failed or the suites did not run. Exit 2: it could not run (no simulator, no Xcode).
# Output of the run goes to GLAMOR_IOS_OUT (default .build/test-ios).
#
# Usage: scripts/test-ios.sh
set -uo pipefail
cd "$(dirname "$0")/.."

refuse() { echo "test-ios: REFUSED, $1" >&2; exit 2; }

[ "$(uname -s)" = "Darwin" ] || refuse "this is not a Mac, so there is no iOS simulator"
command -v xcodebuild >/dev/null 2>&1 || refuse "xcodebuild is not installed (Xcode is needed to run the iOS tests)"
xcrun simctl help >/dev/null 2>&1 || refuse "xcrun simctl is not available (install Xcode's simulator tools)"

OUT="$(mkdir -p "${GLAMOR_IOS_OUT:-.build/test-ios}" && cd "${GLAMOR_IOS_OUT:-.build/test-ios}" && pwd)"
xcrun simctl list devices available -j >"$OUT/devices.json" 2>"$OUT/devices.err" || refuse "simctl could not list the simulators (see $OUT/devices.err)"

# "<udid> <state> <name>" of the chosen device; empty when there is no iPhone simulator.
PICK="$(WANT="${GLAMOR_IOS_SIMULATOR:-}" python3 -I -c '
import json, os, re, sys
want = os.environ.get("WANT", "")
data = json.load(open(sys.argv[1]))
def version(runtime):
    m = re.search(r"iOS-(\d+(?:-\d+)*)$", runtime)
    return tuple(int(p) for p in m.group(1).split("-")) if m else None
runtimes = sorted((r for r in data["devices"] if version(r) is not None), key=version, reverse=True)
for runtime in runtimes:
    for device in data["devices"][runtime]:
        if not device.get("isAvailable", True):
            continue
        if want:
            if want in (device["udid"], device["name"]):
                print(device["udid"], device["state"], device["name"]); sys.exit(0)
        elif device["name"].startswith("iPhone"):
            print(device["udid"], device["state"], device["name"]); sys.exit(0)
' "$OUT/devices.json")" || refuse "could not read the simulator list"
[ -n "$PICK" ] || refuse "no iOS simulator${GLAMOR_IOS_SIMULATOR:+ named $GLAMOR_IOS_SIMULATOR} is installed (Xcode, Settings, Components, iOS Simulator; xcrun simctl list devices available shows none)"

UDID="${PICK%% *}"
REST="${PICK#* }"
STATE="${REST%% *}"
NAME="${REST#* }"
echo "test-ios: simulator $NAME ($UDID), $STATE"

# SwiftUI publishes accessibility elements only when the simulator has these two preferences on, as VoiceOver
# turns them on for a person. A fresh simulator has them off, so the tree tests would read an empty tree.
# They are preferences of this one simulator, not of the Mac; the script leaves them on.
[ "$STATE" = "Booted" ] || xcrun simctl boot "$UDID" >"$OUT/boot.log" 2>&1 || refuse "the simulator $NAME did not boot (see $OUT/boot.log)"
xcrun simctl bootstatus "$UDID" >>"$OUT/boot.log" 2>&1
for key in ApplicationAccessibilityEnabled AutomationEnabled; do
    xcrun simctl spawn "$UDID" defaults write com.apple.Accessibility "$key" -bool true ||
        refuse "could not switch $key on in the simulator $NAME"
done

# The accessibility services read the two preferences when the simulator starts: start it again after writing them.
xcrun simctl shutdown "$UDID" >>"$OUT/boot.log" 2>&1
xcrun simctl boot "$UDID" >>"$OUT/boot.log" 2>&1 || refuse "the simulator $NAME did not boot again (see $OUT/boot.log)"
xcrun simctl bootstatus "$UDID" >>"$OUT/boot.log" 2>&1
echo "test-ios: accessibility in the simulator: $(xcrun simctl spawn "$UDID" defaults read com.apple.Accessibility ApplicationAccessibilityEnabled 2>&1 | tail -1) $(xcrun simctl spawn "$UDID" defaults read com.apple.Accessibility AutomationEnabled 2>&1 | tail -1)"

# No parallel testing: xcodebuild would run the tests on clones of the simulator, which do not carry the preferences.
xcodebuild test -scheme Glamor-Package -destination "id=$UDID" -parallel-testing-enabled NO >"$OUT/xcodebuild.log" 2>&1
STATUS=$?
grep -iE "Clone [0-9]+ of|Testing started|Test Suite .* started on" "$OUT/xcodebuild.log" | head -5

[ "$STATE" = "Shutdown" ] && xcrun simctl shutdown "$UDID" >/dev/null 2>&1
[ "$STATE" = "Booted" ] && xcrun simctl boot "$UDID" >/dev/null 2>&1

if [ "$STATUS" -ne 0 ]; then
    echo "test-ios: FAIL, xcodebuild test exited $STATUS (see $OUT/xcodebuild.log)" >&2
    # The system's own noise also says "failed", and a crash or a timeout says none of the usual words: name both, then show the end.
    grep -E "✘|error:|recorded an issue|failed after|Failing tests|TEST FAILED|[Cc]rash|Fatal error|Restarting after|timed out|exceeded" "$OUT/xcodebuild.log" | head -40 >&2
    echo "test-ios: the last lines of the log:" >&2
    tail -60 "$OUT/xcodebuild.log" >&2
    exit 1
fi
# A run that built but executed nothing must not pass: the iOS suites have to appear in the log.
for suite in SidebarIntegrationTestsIOS SidebarItemTestsIOS; do
    grep -q "$suite" "$OUT/xcodebuild.log" || { echo "test-ios: FAIL, the suite $suite did not run (see $OUT/xcodebuild.log)" >&2; exit 1; }
done
grep -E "Test run with .* passed" "$OUT/xcodebuild.log" | tail -1
echo "test-ios: PASS on $NAME"
