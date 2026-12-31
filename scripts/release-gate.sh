#!/usr/bin/env bash
# The local release gate: checks CI runs too (.github/workflows/checks.yml), the snapshots against their stored baselines, then
# the window check. CONTRIBUTING.md › Release gate lists every step and where it runs.
# The window check needs a logged-in macOS 26 session with Accessibility and Screen Recording permission,
# so CI does not run it; this script is the one place that does, before a tag.
# Every step runs even when an earlier one fails. Exit 0: every step passed. Exit 1: a step failed.
# Output of each step goes to GLAMOR_GATE_OUT (default .build/release-gate); the summary goes to the terminal.
# The release report, release-report.md in the same folder, lists every step with its result, the scenes
# the window check ran, and what the consumer build proved.
# Keep the folder with the release: window-check.log in it is the only record of the window check.
#
# Usage: scripts/release-gate.sh [--strict]    # --strict also fails the window check on UNPROVEN lines
set -uo pipefail
cd "$(dirname "$0")/.."
OUT="$(mkdir -p "${GLAMOR_GATE_OUT:-.build/release-gate}" && cd "${GLAMOR_GATE_OUT:-.build/release-gate}" && pwd)"
STRICT=()
[ "${1:-}" = "--strict" ] && STRICT=(--strict)

# One run at a time: wait for the self-hosted runner when the helper exists. Check `uptime` yourself first:
# a run under a 1-minute load of 10 or more fails for no reason.
RUN=()
[ -x "$HOME/.claude/bin/when-runner-idle" ] && RUN=("$HOME/.claude/bin/when-runner-idle")

FAILED=0
RESULTS=()   # one "PASS name" or "FAIL name" per step, for the release report
step() {
    local name="$1"; shift
    if "${RUN[@]}" "$@" >"$OUT/$name.log" 2>&1; then
        echo "PASS   $name"
        RESULTS+=("PASS|$name")
    else
        echo "FAIL   $name (exit $?, see $OUT/$name.log)"
        FAILED=$((FAILED + 1))
        RESULTS+=("FAIL|$name")
    fi
}

step vendor-tokens scripts/vendor-tokens.sh --check
step tokens-latest scripts/vendor-tokens.sh --latest
step tokens-json python3 -I -B scripts/tokens-json.py --check
step check-colors scripts/check-colors.sh
step check-sizes scripts/check-sizes.sh
step check-motion scripts/check-motion.sh
step motion-lines python3 -I -B scripts/motion-lines.py
step swift-test swift test
step ios-build xcodebuild build -scheme Glamor -destination 'generic/platform=iOS' -quiet
step snapshots scripts/check-snapshots.sh
# The iOS-only tests on a simulator. With no simulator on this Mac the step FAILS with the reason: it never skips.
step ios-test scripts/test-ios.sh
# A consumer of the candidate: builds Tests/Consumer against this checkout and runs its self-check. macOS only.
step consumer-build scripts/check-consumer.sh

if [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ]; then
    step window-check scripts/check-window.sh ${STRICT[@]+"${STRICT[@]}"}
    # A CHECK line ends in PASS or FAIL (tab separated); an UNPROVEN line starts with UNPROVEN.
    W="$OUT/window-check.log"; T=$'\t'
    echo "       window lines: PASS $(grep -c -E "^CHECK${T}.*${T}PASS\$" "$W"), FAIL $(grep -c -E "^CHECK${T}.*${T}FAIL\$" "$W"), UNPROVEN $(grep -c -E "^UNPROVEN${T}" "$W")"
else
    echo "FAIL   window-check (needs macOS 26 or later)"
    FAILED=$((FAILED + 1))
    RESULTS+=("FAIL|window-check")
fi

# The release report: the candidate, every step with its result, and what the consumer build proved.
REPORT="$OUT/release-report.md"
{
    echo "# Glamor release gate"
    echo
    echo "- Candidate: $(git rev-parse HEAD)$([ -z "$(git status --porcelain)" ] || echo " (uncommitted changes)")"
    echo "- Date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "- Result: $([ "$FAILED" -eq 0 ] && echo "every step passed" || echo "$FAILED step(s) failed")"
    echo
    echo "| Step | Result |"
    echo "|---|---|"
    for r in ${RESULTS[@]+"${RESULTS[@]}"}; do echo "| ${r#*|} | ${r%%|*} |"; done
    echo
    echo "## Window check"
    echo
    # check-window.sh prints "== scene / scenario / mode (gallery pid N, launch N)" for every launch; a second launch of the same run counts once.
    SCENES="$(sed -n 's/^== \([^ ]*\) \/ \([^ ]*\) \/ \([^ ]*\) (gallery.*/\1 \2-\3/p' "$OUT/window-check.log" 2>/dev/null | awk '
        !seen[$0]++ { if (!($1 in runs)) order[++n] = $1; runs[$1] = runs[$1] (runs[$1] ? ", " : "") $2 }
        END { for (i = 1; i <= n; i++) print "| " order[i] " | " runs[order[i]] " |" }')"
    if [ -n "$SCENES" ]; then
        echo "| Scene | Runs (scenario-mode) |"
        echo "|---|---|"
        echo "$SCENES"
    else
        echo "No scene ran: see window-check.log."
    fi
    echo
    echo "## Consumer build"
    echo
    echo "A small Mac app (Tests/Consumer, Swift 6 language mode) that depends on Glamor by path and uses its public API only."
    echo
    echo '```'
    if [ -f "$OUT/consumer-build.log" ]; then grep -E '^(consumer:|self-check)' "$OUT/consumer-build.log" || echo "no result line: see consumer-build.log"; else echo "the step did not run"; fi
    echo '```'
} >"$REPORT"
echo "       release report: $REPORT"

[ "$FAILED" -eq 0 ] && { echo "release gate: every step passed"; exit 0; }
echo "release gate: $FAILED step(s) failed"
exit 1
