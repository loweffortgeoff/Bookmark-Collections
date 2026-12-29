#!/usr/bin/env bash
#
# screenshots.sh - App Store screenshot pipeline for Tucked.
#
# `setup` builds a seeded copy of the app and opens it, on its own simulator or on
# this Mac. You go to the screen you want. `shot` saves what is on display.
#
#     scripts/screenshots.sh setup                 # iPhone
#     scripts/screenshots.sh setup ipad            # or duo, mac, all
#     scripts/screenshots.sh shot library-grid     # iPhone
#     scripts/screenshots.sh shot ipad library-grid
#     scripts/screenshots.sh shot duo library-grid           # open or folded
#
# On Mac, take the pictures yourself: Shift-Command-4, Space, then Option-click the window.
#
# Run `setup` again any time to reset to the clean seeded library.
# Light mode:     APPEARANCE=light scripts/screenshots.sh setup
# Other folder:   SCREENSHOT_OUT_DIR=~/Desktop/Shots scripts/screenshots.sh shot library-grid


set -euo pipefail

APPEARANCE="${APPEARANCE:-dark}"   # dark | light
VERSION="1.5.0"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$REPO_ROOT/build/Screenshots.noindex"
OUT_DIR="${SCREENSHOT_OUT_DIR:-$HOME/Documents/Dev Workstation/App Images/ASC Screenshots/Tucked/Captures/$VERSION}"
BUNDLE="com.loweffortapps.BookmarkCollections"

usage() {
    echo "usage: screenshots.sh setup [iphone|ipad|duo|mac|all]" >&2
    echo "       screenshots.sh shot [iphone|ipad|duo] <name>" >&2
    exit 1
}

# ---- Simulators -----------------------------------------------------------------
# Each platform has its own "Tucked Shots" simulator, so setup never touches another one.
sim_name() {
    case "$1" in
        iphone) echo "Tucked Shots iPhone" ;;
        ipad)   echo "Tucked Shots iPad" ;;
        duo)    echo "Tucked Shots Duo" ;;
    esac
}

sim_type() {
    case "$1" in
        iphone) echo "iPhone-18-Pro-Max" ;;
        ipad)   echo "iPad-Pro-13-inch-M5-12GB" ;;
        duo)    echo "iPhone-Duo" ;;
    esac
}

udid() {
    xcrun simctl list devices available --json | /usr/bin/python3 -c 'import json, sys
hits = [d["udid"] for devices in json.load(sys.stdin)["devices"].values() for d in devices if d["name"] == sys.argv[1]]
print(hits[-1] if hits else "")' "$(sim_name "$1")"
}

newest_runtime() {
    xcrun simctl list runtimes available --json | /usr/bin/python3 -c 'import json, sys
ios = [r for r in json.load(sys.stdin)["runtimes"] if r["platform"] == "iOS"]
print(max(ios, key=lambda r: [int(n) for n in r["version"].split(".")])["identifier"])'
}

# ---- Build ----------------------------------------------------------------------
build() {
    local destination="$1" log="$WORK/build.log"
    echo "Building the seeded app..."
    local platform=sim dir="$WORK"
    if [[ "$destination" == platform=macOS ]]; then
        platform=mac
        dir="$WORK/mac"
    fi
    /usr/bin/python3 "$REPO_ROOT/scripts/screenshots/prepare.py" "$dir/src" "$platform"
    if ! xcrun xcodebuild -project "$dir/src/BookmarkCollections.xcodeproj" -scheme BookmarkCollections \
        -configuration Debug -destination "$destination" -derivedDataPath "$dir/dd" ARCHS=arm64 build >"$log" 2>&1; then
        grep "error:" "$log" | head -5 >&2 || true
        echo "Build failed. Full log: $log" >&2
        exit 1
    fi
}

# ---- Setup ----------------------------------------------------------------------
setup_sim() {
    local platform="$1" id
    id="$(udid "$platform")"
    if [[ -z "$id" ]]; then
        id="$(xcrun simctl create "$(sim_name "$platform")" \
            "com.apple.CoreSimulator.SimDeviceType.$(sim_type "$platform")" "$(newest_runtime)")"
    fi
    echo "$(sim_name "$platform") ($id)"
    xcrun simctl bootstatus "$id" -b >/dev/null
    xcrun simctl ui "$id" appearance "$APPEARANCE"
    xcrun simctl status_bar "$id" override --time "9:41" --batteryState discharging --batteryLevel 100 \
        --wifiBars 3 --cellularBars 4 --cellularMode active
    # Removing the app also removes its library, so every setup starts from the same seed.
    xcrun simctl uninstall "$id" "$BUNDLE"
    xcrun simctl install "$id" "$WORK/dd/Build/Products/Debug-iphonesimulator/Tucked.app"
    xcrun simctl launch "$id" "$BUNDLE" >/dev/null

    echo "  Ready. Go to a screen, then: scripts/screenshots.sh shot $platform <name>"
}

setup_mac() {
    local app="$WORK/mac/dd/Build/Products/Debug/Tucked Screenshots.app" interface=Dark
    [[ "$APPEARANCE" == light ]] && interface=Light
    xcrun swiftc -parse-as-library "$REPO_ROOT/scripts/screenshots/MacWindow.swift" -o "$WORK/MacWindow"
    "$WORK/MacWindow" "$app" --stop
    build "platform=macOS"
    "$WORK/MacWindow" "$app" --setup -ui-testing -AppleInterfaceStyle "$interface"
    echo "Mac"
    echo "  Ready. Tucked Screenshots is open with the seeded library. Quit and reopen to reset it."
    echo "  To take a picture: Shift-Command-4, Space, then Option-click the window (Option removes the shadow)."
}

setup() {
    local platforms=("$1") platform sims=()
    [[ "$1" == all ]] && platforms=(iphone ipad duo mac)
    mkdir -p "$WORK"
    for platform in "${platforms[@]}"; do
        [[ "$platform" == mac ]] || sims+=("$platform")
    done
    if [[ ${#sims[@]} -gt 0 ]]; then
        build "generic/platform=iOS Simulator"
        for platform in "${sims[@]}"; do setup_sim "$platform"; done
        open "$(xcode-select -p)/../Applications/DeviceHub.app"
        echo "Shots are saved in $OUT_DIR"
    fi
    if [[ "$1" == mac || "$1" == all ]]; then
        setup_mac
    fi
}

# ---- Shot -----------------------------------------------------------------------
# The Duo has two screens. Find the one with this pixel width.
display_uuid() {
    xcrun simctl io "$1" enumerate | /usr/bin/awk -v width="$2" '
        /UUID:/ { id = $2 }
        /Default width:/ && $3 == width { print id; exit }'
}

shot() {
    local platform="$1" name="$2" id folder path n=2
    id="$(udid "$platform")"
    if [[ -z "$id" ]]; then
        echo "Run this first: scripts/screenshots.sh setup $platform" >&2
        exit 1
    fi
    case "$platform" in
        iphone) folder="iPhone" ;;
        ipad)   folder="iPad" ;;
        duo)    folder="Duo" ;;
    esac
    mkdir -p "$OUT_DIR/$folder"
    path="$OUT_DIR/$folder/$name.png"
    while [[ -e "$path" ]]; do   # Never replace an earlier shot.
        path="$OUT_DIR/$folder/$name-$n.png"
        n=$((n + 1))
    done
    if [[ "$platform" == duo ]]; then
        shot_duo "$id" "$path"
    else
        xcrun simctl io "$id" screenshot "$path" 2>/dev/null
    fi || { echo "Could not capture. Is $(sim_name "$platform") running?" >&2; exit 1; }
    echo "Saved $path"
}

# The screen that is off comes out black, which makes a far smaller file. Keep the other one.
shot_duo() {
    local id="$1" path="$2" open="$WORK/duo-open.png" closed="$WORK/duo-closed.png" lit
    xcrun simctl io "$id" screenshot --display "$(display_uuid "$id" 2007)" "$open" 2>/dev/null || return 1
    xcrun simctl io "$id" screenshot --display "$(display_uuid "$id" 1398)" "$closed" 2>/dev/null || return 1
    lit="$open"
    [[ $(stat -f %z "$closed") -gt $(stat -f %z "$open") ]] && lit="$closed"
    cp "$lit" "$path"
}

# ---- Dispatch -------------------------------------------------------------------
command="${1:-}"
[[ $# -gt 0 ]] && shift
case "$command" in
    setup)
        case "${1:-iphone}" in
            iphone|ipad|duo|mac|all) setup "${1:-iphone}" ;;
            *) usage ;;
        esac ;;
    shot)
        platform=iphone
        case "${1:-}" in
            iphone|ipad|duo) platform="$1"; shift ;;
            mac) echo "On Mac: Shift-Command-4, Space, then Option-click the window." >&2; exit 1 ;;
        esac
        [[ $# -eq 1 && -n "$1" && "$1" != */* ]] || usage
        shot "$platform" "$1" ;;
    *) usage ;;
esac
