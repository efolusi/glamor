#!/usr/bin/env bash
# Checks the GlamorGallery window on this Mac, as a user sees it, with no person at the keyboard:
#   pixel contrast (search placeholder, Deploy label, unfocused search edge, the switch-on track) in light and dark, and with the
#   Increase contrast colours (the gallery's debug flag; SwiftUI's own environment values cannot be set); the label-to-icon gap on the Daily menu button; the VoiceOver strings and
#   AXPress, and the names that appear only after an action (the theme switch after the toggle, "Clear the search"
#   after typing, the sheet title as a heading, the unlabelled spinner "Working"); Tab order, Space and Return.
#   The focus ring (ring mode): after a real Tab key a Primary button and a sidebar row draw it, read from the pixels of their frames, light and dark.
#   The button shape (a Button is a capsule: its corner reads the ground) and the Pro and Soon marks (the marks scene) too.
#   Pictures (the appkit scene): the Deploy glass button, the segmented control, the theme switch and the search field
#   drawn in the real window, in light and dark, compared with Tests/GlamorTests/Baselines/mac-appkit-<mode>.png (the same
#   threshold as the snapshot baselines). GLAMOR_WINDOW_RECORD=1 writes those baselines instead of comparing: open them and look.
# The gallery shows one scene per run (--scene <name>); each scene has its own list of controls in
# scripts/window/WindowCheck.swift. The run lines at the end say which scene each one uses.
# Only that window is captured. Light and dark are the gallery's own appearance (a launch argument); the
# system's appearance, Reduce Transparency, Increase Contrast and Keyboard navigation are never changed.
#
# Needs macOS 26, and Accessibility and Screen Recording permission for the app that runs it.
# Exit 0: no check failed. Exit 1: a check failed. Exit 2: it could not run. With --strict, an UNPROVEN line
# (something the system would not let it test without a settings change) also exits 1.
# Screenshots and tables: GLAMOR_WINDOW_OUT (default .build/window-check).
#
# Usage: scripts/check-window.sh [--strict]
#        GLAMOR_WINDOW_ONLY=<scene> scripts/check-window.sh    run one scene only (for example appkit, to record or look at its pictures)
#        scripts/check-window.sh --scene <scene> --only-ring "<part>" [--only-ring "<part>" ...]
#            the short run: only the ring-single check of those parts (each by its spoken name, as listed in the scene's rings
#            in WindowCheck.swift), light and dark: two windows, about a minute. Repeat the flag for more parts; there is no
#            comma list, since a name may hold a comma ("Alex Morgan, Local · on this Mac"). Only scenes with a ring mode
#            (components, sidebar-a).
#            Example: scripts/check-window.sh --scene components --only-ring "Send reports" --only-ring "Auto update"
#        scripts/check-window.sh --scene <scene> --strings [--only-ring "<part>" ...]
#            the short run with the scene's strings mode in light (one more window): the VoiceOver names, roles and values,
#            the presses and target-row. Alone, or beside --only-ring.
#            Example: scripts/check-window.sh --scene components --strings --only-ring "Send reports" --only-ring "Auto update"
#        scripts/check-window.sh --accent <copper|olive> --only-ring "<part>" [--only-ring ...] [--increase-contrast]
#        scripts/check-window.sh --accent <copper|olive> --scene sidebar-a --only-ring "<part>" ...
#            the short run in that accent theme (the gallery's --accent): the scene's strings (components when no --scene) in light and the parts'
#            ring-single in light and dark (against the theme's own ring colour, which the gallery logs), each ring window
#            saved whole as components-<accent>-<mode>-full.png; for a theme other than copper, a picture fails when any
#            pixel is within deltaE OK 3 of a copper accent value. It implies
#            --strings, and --scene components when no scene is named; the scene needs a ring mode. --increase-contrast adds one window: ring-single in dark with the gallery's
#            Increase contrast colours (its debug flag), pictured too. Three windows, or four; about a minute.
#            Example: scripts/check-window.sh --accent olive --only-ring "Send reports" --only-ring "Auto update" --increase-contrast
#        scripts/check-window.sh --scene <scene> --pictures [--accent <copper|olive>]
#            the picture short run: that scene in light, dark and dark with the gallery's Increase contrast colours, each window
#            saved whole as <scene>-<accent>-<mode>-full.png (<scene>-<mode>-full.png with no --accent), with the helper's shot
#            mode. It needs no ring and no focusable part, so a scene of marks only works. For a theme other than copper each
#            picture fails when any pixel is within deltaE OK 3 of a copper accent value. Goes with no --only-ring, --strings
#            or --increase-contrast. Three windows, about a minute.
#            Example: scripts/check-window.sh --scene marks --accent olive --pictures
#        scripts/check-window.sh --print-args ...   print how the arguments were read and stop (WindowCheckRingSingleTests)
set -uo pipefail
cd "$(dirname "$0")/.."
STRICT=0
SCENE_ARG=""
ONLY_RING=""
PRINT_ARGS=0
STRINGS=0
ACCENT=""
INCREASED=0
PICTURES=0
while [ $# -gt 0 ]; do
    case "$1" in
        --strict) STRICT=1 ;;
        --scene) [ $# -ge 2 ] || { echo "--scene needs a scene name" >&2; exit 2; }; SCENE_ARG=$2; shift ;;
        --only-ring) [ $# -ge 2 ] && [ -n "$2" ] || { echo "--only-ring needs a part's name" >&2; exit 2; }
            ONLY_RING="${ONLY_RING:+$ONLY_RING$'\n'}$2"; shift ;;
        --print-args) PRINT_ARGS=1 ;;
        --strings) STRINGS=1 ;;
        --accent) [ $# -ge 2 ] || { echo "--accent needs copper or olive" >&2; exit 2; }
            case "$2" in copper|olive) ACCENT=$2 ;; *) echo "--accent takes copper or olive, not \"$2\"" >&2; exit 2 ;; esac; shift ;;
        --increase-contrast) INCREASED=1 ;;
        --pictures) PICTURES=1 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
    shift
done
if [ "$PICTURES" = 1 ]; then
    [ -n "$SCENE_ARG" ] || { echo "--pictures needs --scene" >&2; exit 2; }
    # The scene must be one the helper knows (its scenes list in WindowCheck.swift), or the gallery opens nothing to picture.
    grep -Eq "^    \"$SCENE_ARG\": SceneSpec\(" scripts/window/WindowCheck.swift \
        || { echo "unknown scene \"$SCENE_ARG\" (see scenes in scripts/window/WindowCheck.swift)" >&2; exit 2; }
    [ -z "$ONLY_RING" ] && [ "$STRINGS" = 0 ] && [ "$INCREASED" = 0 ] \
        || { echo "--pictures goes with no --only-ring, --strings or --increase-contrast (it pictures dark Increase contrast itself)" >&2; exit 2; }
elif [ -n "$ACCENT" ]; then
    [ -n "$ONLY_RING" ] || { echo "--accent needs at least one --only-ring part, or --scene and --pictures" >&2; exit 2; }
    SCENE_ARG=${SCENE_ARG:-components}
    STRINGS=1
fi
[ "$INCREASED" = 0 ] || [ -n "$ACCENT" ] || { echo "--increase-contrast goes with --accent" >&2; exit 2; }
if [ "$PICTURES" = 0 ] && { [ -n "$ONLY_RING" ] || [ -n "$SCENE_ARG" ] || [ "$STRINGS" = 1 ]; }; then
    [ -n "$SCENE_ARG" ] && { [ -n "$ONLY_RING" ] || [ "$STRINGS" = 1 ]; } \
        || { echo "--scene goes with --only-ring, --strings or --pictures, and they need --scene" >&2; exit 2; }
    if [ -n "$ONLY_RING" ]; then
        case "$SCENE_ARG" in components|sidebar-a) ;; *) echo "scene $SCENE_ARG has no ring mode (components, sidebar-a)" >&2; exit 2 ;; esac
    fi
fi
if [ "$PRINT_ARGS" = 1 ]; then
    printf 'strict=%s\tscene=%s\tonly-ring=%s\tstrings=%s\taccent=%s\tincrease-contrast=%s\tpictures=%s\n' "$STRICT" "$SCENE_ARG" "${ONLY_RING//$'\n'/ | }" "$STRINGS" "$ACCENT" "$INCREASED" "$PICTURES"
    exit 0
fi
OUT="$(mkdir -p "${GLAMOR_WINDOW_OUT:-.build/window-check}" && cd "${GLAMOR_WINDOW_OUT:-.build/window-check}" && pwd)"

[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ] || { echo "needs macOS 26 or later" >&2; exit 2; }

# A locked screen hides every window from the accessibility tree: each launch would print "the gallery window did not
# appear" and nothing would be checked (runs 1 and 4 of the v0.4.0 check were lost that way). Stop at once instead.
if ioreg -n Root -d1 -a 2>/dev/null | grep -A1 'IOConsoleLocked' | grep -q '<true/>'; then
    echo "the screen is locked: unlock the Mac (and keep it awake), then run again" >&2
    exit 2
fi

# --strict needs Keyboard navigation on (System Settings, Keyboard): without it Tab and Space cannot be tested and
# every key check would end UNPROVEN after ten minutes. Stop at once with a plain line instead.
if [ "$STRICT" = 1 ]; then
    kbmode=$(defaults read NSGlobalDomain AppleKeyboardUIMode 2>/dev/null || echo 0)
    [ "$kbmode" -ge 2 ] || { echo "Keyboard navigation is off: turn it on in System Settings, Keyboard, then run again" >&2; exit 2; }
fi

# One run at a time, and not under load: wait for the self-hosted runner, and for a 1-minute load under 10.
RUN=()
[ -x "$HOME/.claude/bin/when-runner-idle" ] && RUN=("$HOME/.claude/bin/when-runner-idle")
for _ in $(seq 1 60); do
    load=$(uptime | sed -E 's/.*load averages?: ([0-9]+)[.,].*/\1/')
    [ "$load" -lt 10 ] && break
    sleep 5
done
[ "$load" -lt 10 ] || { echo "load average $load is 10 or more; not running" >&2; exit 2; }

"${RUN[@]}" swift build --product GlamorGallery >"$OUT/build.log" 2>&1 || { tail -20 "$OUT/build.log" >&2; exit 2; }
GALLERY="$(swift build --show-bin-path)/GlamorGallery"
mkdir -p "$OUT/bin"
# Top-level code is allowed only in a file named main.swift when swiftc compiles more than one file, so the helper is built
# from a copy under that name, with the pure pixel logic of ring-single beside it.
cp scripts/window/WindowCheck.swift "$OUT/bin/main.swift"
"${RUN[@]}" swiftc -O -o "$OUT/bin/windowcheck" "$OUT/bin/main.swift" scripts/window/RingSingleReading.swift >"$OUT/helper-build.log" 2>&1 \
    || { tail -20 "$OUT/helper-build.log" >&2; exit 2; }
CHECK="$OUT/bin/windowcheck"
# Stop before 36 launches when the app that runs this script may not read or capture windows.
"$CHECK" trusted || exit 2

PID=""
stop() { [ -n "$PID" ] && kill "$PID" 2>/dev/null && wait "$PID" 2>/dev/null; PID=""; }
trap stop EXIT

failed=0
unproven=0
# Set once a gallery window has appeared; until then a missing window means nothing can be checked.
shown=0
# scene <name>: the gallery scene the run lines after it use (the gallery's --scene, the name of its list in WindowCheck.swift).
SCENE=components
scene() { SCENE=$1; }
ONLY="${GLAMOR_WINDOW_ONLY:-}"
# The name of a whole-window picture taken after the mode (the accent short run), or empty.
SHOT=""
# run <scenario> <mode> <gallery args...>: launch the gallery, run one mode against its PID, stop that PID.
# The gallery runs in English (-AppleLanguages): WindowCheck.swift looks controls up by their English names
# ("Daily", "Deploy"), so a Mac set to Indonesian would otherwise fail every lookup.
run() {
    local scenario=$1 mode=$2
    shift 2
    [ -z "$ONLY" ] || [ "$ONLY" = "$SCENE" ] || return 0
    # The window can miss its first launch (run 8 of v0.4.0: "marks / dark" never showed one, and 8 checks were gone with no FAIL line):
    # launch twice before giving up, and give up with a FAIL line that is counted like any other.
    local attempt
    for attempt in 1 2; do
        "$GALLERY" --scene "$SCENE" --log-activations "$@" -AppleLanguages '(en)' >"$OUT/gallery-$SCENE-$scenario-$mode.log" 2>&1 &
        PID=$!
        echo "== $SCENE / $scenario / $mode (gallery pid $PID, launch $attempt)"
        for _ in $(seq 1 40); do "$CHECK" ready "$PID" "$SCENE" && break; sleep 0.5; done
        "$CHECK" ready "$PID" "$SCENE" && break
        echo "the gallery window did not appear" >&2; "$CHECK" dump "$PID" 2>&1 | head -40; stop
    done
    if [ -z "$PID" ]; then
        # No window on the first run: the lock check above reads the screen only once, before the build, so a screen that locked or slept
        # later (or a gallery that cannot start) shows up here, and every later run would fail the same way.
        # Stop now with nothing checked instead of failing every scene.
        if [ "$shown" -eq 0 ]; then
            echo "the first gallery window did not appear (the screen locked or asleep, or a gallery that cannot start); nothing was checked" >&2
            exit 2
        fi
        echo "CHECK	setup	$scenario	the gallery window appears for $SCENE / $mode	did not appear in 2 launches	appears	FAIL"
        failed=1
        return
    fi
    shown=1
    # An inactive window gets the system's inactive material (grey, untinted), so the pixel checks must run
    # with the gallery in front: bring that one process forward by PID (no other app is touched).
    osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $PID) to true" >/dev/null 2>&1 || true
    sleep 1
    front=$(osascript -e "tell application \"System Events\" to get frontmost of (first process whose unix id is $PID)" 2>/dev/null || echo unknown)
    echo "WINDOW	$scenario	gallery is the front app: $front"
    echo "ENV	$scenario	$(grep '^environment:' "$OUT/gallery-$SCENE-$scenario-$mode.log" | head -1)"
    local out status ink
    # The ring colour the gallery says it draws in this launch (its theme, its mode); the helper reads G.focus without it.
    ink=$(sed -n 's/^accent-focus: //p' "$OUT/gallery-$SCENE-$scenario-$mode.log" | head -1)
    out=$(GLAMOR_FOCUS_INK="$ink" GLAMOR_ACCENT="$ACCENT" "$CHECK" "$mode" "$PID" "$scenario" "$OUT" "$SCENE"); status=$?
    echo "$out"
    [ $status -eq 1 ] && failed=1
    # A mode that prints no CHECK and no UNPROVEN line proved nothing: that is a failure, not a pass by silence.
    if ! echo "$out" | grep -q -e '^CHECK' -e '^UNPROVEN'; then
        echo "CHECK	silent	$scenario	$SCENE / $mode printed no CHECK and no UNPROVEN line	no line	at least one line	FAIL"
        failed=1
    fi
    [ $status -ge 2 ] && { echo "windowcheck stopped with status $status" >&2; stop; exit 2; }
    echo "$out" | grep -q '^UNPROVEN' && unproven=1
    # The accent short run keeps the whole window of each ring run, for a person to look at.
    if [ -n "$SHOT" ]; then
        out=$(GLAMOR_ACCENT="$ACCENT" "$CHECK" shot "$PID" "$SHOT" "$OUT" "$SCENE"); status=$?
        echo "$out"
        [ $status -eq 1 ] && failed=1
        [ $status -ge 2 ] && { echo "windowcheck shot stopped with status $status" >&2; stop; exit 2; }
    fi
    stop
}

finish() {
    echo "== screenshots and tables: $OUT"
    [ "$failed" -eq 0 ] || { echo "FAILED: see the FAIL lines above"; exit 1; }
    [ "$STRICT" -eq 1 ] && [ "$unproven" -eq 1 ] && { echo "FAILED: --strict and something is UNPROVEN"; exit 1; }
    echo "no check failed$([ "$unproven" -eq 1 ] && echo '; UNPROVEN lines above were not tested')"
    exit 0
}

# The short run: with --pictures, three whole windows of the scene; otherwise the named parts' ring-single, light and dark (GLAMOR_ONLY_RING holds one name per line), and with --strings
# the scene's strings mode in light.
if [ -n "$SCENE_ARG" ]; then
    scene "$SCENE_ARG"
    THEME=()
    [ -n "$ACCENT" ] && THEME=(--accent "$ACCENT")
    # The picture short run: the helper's shot mode is the mode, and the scenario is the picture's name.
    if [ "$PICTURES" = 1 ]; then
        name="$SCENE${ACCENT:+-$ACCENT}"
        run "$name-light-full" shot --appearance light ${THEME[@]+"${THEME[@]}"}
        run "$name-dark-full" shot --appearance dark ${THEME[@]+"${THEME[@]}"}
        run "$name-dark-increased-full" shot --appearance dark --increase-contrast ${THEME[@]+"${THEME[@]}"}
        finish
    fi
    [ "$STRINGS" = 1 ] && run light strings --appearance light ${THEME[@]+"${THEME[@]}"}
    if [ -n "$ONLY_RING" ]; then
        export GLAMOR_ONLY_RING="$ONLY_RING"
        [ -n "$ACCENT" ] && SHOT="$SCENE-$ACCENT-light-full"
        run light ring-single --appearance light ${THEME[@]+"${THEME[@]}"}
        [ -n "$ACCENT" ] && SHOT="$SCENE-$ACCENT-dark-full"
        run dark ring-single --appearance dark ${THEME[@]+"${THEME[@]}"}
        if [ "$INCREASED" = 1 ]; then
            SHOT="$SCENE-$ACCENT-dark-increased-full"
            run dark-increased ring-single --appearance dark --increase-contrast ${THEME[@]+"${THEME[@]}"}
        fi
        SHOT=""
    fi
    finish
fi

scene components
run light pixels --appearance light
run dark pixels --appearance dark
run light-increased pixels --appearance light --increase-contrast
run dark-increased pixels --appearance dark --increase-contrast
run light strings --appearance light
run light sheet --appearance light --open-sheet
run light keys --appearance light
# The focus ring after a real Tab, on a Primary button ("Save"), in light and dark.
run light ring --appearance light
run dark ring --appearance dark

scene sidebar-a
run light pixels --appearance light
run dark pixels --appearance dark
run light-increased pixels --appearance light --increase-contrast
run dark-increased pixels --appearance dark --increase-contrast
run light strings --appearance light
run light keys --appearance light
# The focus ring after a real Tab, on the "Home" row, in light and dark.
run light ring --appearance light
run dark ring --appearance dark

scene sidebar-b
run light pixels --appearance light
run dark pixels --appearance dark
run light-increased pixels --appearance light --increase-contrast
run dark-increased pixels --appearance dark --increase-contrast
run light strings --appearance light
run light keys --appearance light

scene profile
run light pixels --appearance light
run dark pixels --appearance dark
run light-increased pixels --appearance light --increase-contrast
run dark-increased pixels --appearance dark --increase-contrast
run light strings --appearance light
run light keys --appearance light

# The Pro and Soon marks: word and outline pixels in four modes, and the spoken words.
scene marks
run light pixels --appearance light
run dark pixels --appearance dark
run light-increased pixels --appearance light --increase-contrast
run dark-increased pixels --appearance dark --increase-contrast
run light strings --appearance light

# The fold chips, the detail panel and the table readout: the spoken names.
scene fold
run light strings --appearance light

scene detail
run light strings --appearance light

scene readout
run light strings --appearance light

# The connection page's parts: the places, the back link and the explain box's link, and the parts' spoken lines.
scene connection
run light strings --appearance light

# The live switch and the check list: the switches' names and values, a check's words and status, and the message that opens.
scene live
run light strings --appearance light

scene checks
run light strings --appearance light

# The isometric scene: one named picture, and the others skipped.
scene isometric
run light strings --appearance light

# The four AppKit-drawn controls as a picture: ImageRenderer cannot draw them, a real window can.
scene appkit
run light picture --appearance light
run dark picture --appearance dark

finish
