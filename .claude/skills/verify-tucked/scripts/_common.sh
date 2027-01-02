# Shared by the verify-tucked helpers. Source, don't execute.
BUNDLE_ID="com.loweffortapps.BookmarkCollections"
REPO_ROOT="$(git rev-parse --show-toplevel)" || exit 2
[ -f "$REPO_ROOT/BookmarkCollections.xcodeproj/project.pbxproj" ] || { echo "Run from the Bookmark-Collections checkout" >&2; exit 2; }
[ "${BASH_SOURCE[0]}" -ef "$REPO_ROOT/.claude/skills/verify-tucked/scripts/_common.sh" ] || { echo "Run this helper from its own checkout" >&2; exit 2; }
if [ "${CODEX_CHECK_ROOT_ONLY:-}" = 1 ]; then echo "$REPO_ROOT"; exit 0; fi
DERIVED="$REPO_ROOT/build/VerifyDerivedData.noindex"  # .noindex: hidden from Spotlight
APP_PRODUCT="$DERIVED/Build/Products/Debug-iphonesimulator/Tucked.app"
RUN_ID="${RUN_ID:-$(date +%Y%m%d-%H%M%S)}"
ARTIFACTS="$REPO_ROOT/build/verify-artifacts/$RUN_ID"

need_ad() {
  if [ -z "${AD:-}" ] || [ ! -x "$AD" ]; then
    echo "FAIL: \$AD is not set to an executable agent-device path. Call device_open and export AD=<command>." >&2
    exit 2
  fi
}
