#!/usr/bin/env bash
# Builds a consumer of the release candidate: Tests/Consumer is a small Mac app that depends on Glamor by path
# and uses only its public API (a window, a Sidebar with a section and rows, the primary and secondary button modifiers).
# It is built in Swift 6 language mode, as a real consumer is; the gallery is not a consumer, it is part of the package.
# Then it runs the app's `--self-check`, which mounts the view in a bare host (no window opens) and checks its size.
# Prints the candidate (the commit the library is at, and whether the tree is clean) and one result line.
# CI runs it on every pull request and push to main, and scripts/release-gate.sh before a tag.
# Exit 0: built and the self-check passed. Exit 1: the build or the self-check failed.
#
# Usage: scripts/check-consumer.sh
set -euo pipefail
cd "$(dirname "$0")/../Tests/Consumer"

candidate="$(git rev-parse --short=8 HEAD)"
[ -z "$(git status --porcelain -- ../..)" ] || candidate="$candidate (uncommitted changes)"
echo "consumer: candidate $candidate"

swift build
check="$(.build/debug/GlamorConsumer --self-check)"
echo "$check"
case "$check" in
    "self-check PASS"*) echo "consumer: built on candidate $candidate, $check" ;;
    *) echo "consumer: the self-check did not pass" >&2; exit 1 ;;
esac
