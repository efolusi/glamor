#!/usr/bin/env bash
# Checks that Glamor views move only through the motion tokens (guidelines/overview.md › Motion).
#
# Fails, outside the files that hold the motion tokens (ALLOWED below), on:
#   a literal curve, duration or loop   withAnimation(  .animation(  .transition(  .spring  .easeIn  .easeOut  .easeInOut
#                                       .linear(  .bouncy  .snappy  .smooth  .interpolatingSpring  .repeatForever
#                                       .repeatCount  .repeating
#   an effect that moves by itself      .scaleEffect  .rotationEffect  .rotation3DEffect  .symbolEffect  .contentTransition
#   or with the next animation          .matchedGeometryEffect  .phaseAnimator  .keyframeAnimator
#   a wait typed as a number            Task.sleep(for: .seconds(1))  Task.sleep(nanoseconds: 300)
# Views use gAnimation(.base, value:), gTransition(.appear(from: .top)) and withGAnimation(.base) { }.
#
# An effect that was read and accepted is on the REVIEWED list with its reason: the file, then the line as written.
# A reviewed line or an allowed file that is no longer in the sources fails too, so neither list outlives its code.
#
# Usage: scripts/check-motion.sh [directory]    # default Sources/Glamor; the lists are checked for stale rows only there
set -euo pipefail
cd "$(dirname "$0")/.."
DEFAULT="Sources/Glamor"
DIR="${1:-$DEFAULT}"

ALLOWED=(Motion/Motion.swift iOS/Motion+iOS.swift iOS/PhoneMotion+iOS.swift)

# file|the line, without its indent|why it may stay
REVIEWED=(
    "macOS/SidebarSectionBody.swift|.rotationEffect(.degrees(isExpanded ? 90 : 0))|the chevron turns with withGAnimation(.fast) and jumps with Reduce Motion"
    "macOS/Feedback.swift|.contentTransition(.symbolEffect(.replace))|CopyButton: the symbol replace of Motion rule 4, timed by gAnimation(.fast)"
    "macOS/SpinnerGate.swift|.contentTransition(.symbolEffect(.replace))|RunSymbol: the symbol replace of Motion rule 4, timed by gAnimation(.fast)"
)

PATTERN='\bwithAnimation\b|\.animation\(|\.transition\(|\.spring\b|\.easeIn\b|\.easeOut\b|\.easeInOut\b|\.linear\(|\.bouncy\b|\.snappy\b|\.smooth\b|\.interpolatingSpring\b|\.repeatForever\b|\.repeatCount\b|\.repeating\b'
PATTERN+='|\.scaleEffect\b|\.rotationEffect\b|\.rotation3DEffect\b|\.symbolEffect\b|\.contentTransition\b|\.matchedGeometryEffect\b|\.phaseAnimator\b|\.keyframeAnimator\b'
PATTERN+='|Task\.sleep\((nanoseconds:|(for: *)?(Duration)?\.(seconds|milliseconds|microseconds|nanoseconds)\()'

found=""
while IFS= read -r hit; do
    path="${hit%%:*}"
    code="${hit#*:}"; code="${code#*:}"
    code="${code#"${code%%[![:space:]]*}"}"
    skip=""
    for file in "${ALLOWED[@]}"; do
        if [[ "$path" == */"$file" ]]; then skip=1; fi
    done
    for row in "${REVIEWED[@]}"; do
        file="${row%%|*}"; line="${row#*|}"; line="${line%|*}"
        if [[ "$path" == */"$file" && "$code" == "$line" ]]; then skip=1; fi
    done
    [ -n "$skip" ] || found+="$hit"$'\n'
done < <(grep -rnE --include='*.swift' -- "$PATTERN" "$DIR" || true)

stale=""
if [ "$DIR" = "$DEFAULT" ]; then
    for file in "${ALLOWED[@]}"; do
        [ -f "$DIR/$file" ] || stale+="ALLOWED names $file, which does not exist"$'\n'
    done
    for row in "${REVIEWED[@]}"; do
        file="${row%%|*}"; line="${row#*|}"; line="${line%|*}"
        grep -qF -- "$line" "$DIR/$file" || stale+="REVIEWED names a line $file does not have: $line"$'\n'
    done
fi

if [ -n "$found$stale" ]; then
    printf '%s' "$found$stale"
    [ -z "$found" ] || echo "Motion outside the tokens: use G.Motion (gAnimation, gTransition, withGAnimation) from Glamor's Motion.swift." >&2
    [ -z "$stale" ] || echo "Remove the stale rows from scripts/check-motion.sh." >&2
    exit 1
fi
echo "Motion: every animation in $DIR uses the motion tokens."
