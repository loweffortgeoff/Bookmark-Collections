#!/bin/bash
# Install a persistent, signed Mac test copy alongside the App Store app.
set -euo pipefail

PROJECT_DIR="${TUCKED_TEST_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$PROJECT_DIR"

if [[ "${CONFIGURATION:-Debug}" != "Debug" ]]; then
  echo "Only Debug is isolated on Mac. Use Archive for distribution." >&2
  exit 1
fi

APP_NAME="Tucked Testing"
BUNDLE_ID="com.loweffortapps.BookmarkCollections.Testing"
SHARE_BUNDLE_ID="$BUNDLE_ID.ShareExtension"
WIDGET_BUNDLE_ID="$BUNDLE_ID.TuckedWidgets"
EXPECTED_SCHEME="com.loweffortapps.tucked.testing"
EXPECTED_APP_GROUP="group.com.loweffortapps.BookmarkCollections.Testing"
EXPECTED_CLOUDKIT_CONTAINER="iCloud.com.loweffortapps.BookmarkCollections"
EXPECTED_TEAM_ID="2R5TZD4XAH"

DERIVED_DATA_PATH="build/Testing.noindex"
BUILT_APP="$DERIVED_DATA_PATH/Build/Products/Debug/$APP_NAME.app"
APPLICATIONS_DIR="$HOME/Applications"
INSTALL_PATH="$APPLICATIONS_DIR/$APP_NAME.app"
LOCK_DIR="$APPLICATIONS_DIR/.tucked-testing-install.lock.noindex"
TX_PREFIX="$APPLICATIONS_DIR/.tucked-testing-tx.noindex."

# Test-only command seams; production defaults remain fixed.
LSREGISTER="${TUCKED_TEST_LSREGISTER:-/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister}"
XCODEBUILD_BIN="${TUCKED_TEST_XCODEBUILD:-xcodebuild}"
CODESIGN_BIN="${TUCKED_TEST_CODESIGN:-codesign}"
SECURITY_BIN="${TUCKED_TEST_SECURITY:-security}"
DITTO_BIN="${TUCKED_TEST_DITTO:-ditto}"
PGREP_BIN="${TUCKED_TEST_PGREP:-pgrep}"
OPEN_BIN="${TUCKED_TEST_OPEN:-open}"
MV_BIN="${TUCKED_TEST_MV:-mv}"
RM_BIN="${TUCKED_TEST_RM:-rm}"
PLUTIL_BIN="${TUCKED_TEST_PLUTIL:-plutil}"

PHASE="init"
LOCK_ACQUIRED=0
TX_DIR=""
STAGED_APP=""
RECOVERY_DIR=""
RECOVERY_APP=""
QUARANTINE_DIR=""
QUARANTINE_APP=""
HAD_OLD_APP=0
INTERRUPTED_SIGNAL=""

die() {
  echo "$*" >&2
  exit 1
}

print_manual_recovery() {
  echo "Manual recovery required:" >&2
  if [[ -n "$RECOVERY_APP" && -d "$RECOVERY_APP" ]]; then
    echo "  Previous Tucked Testing bundle preserved at: $RECOVERY_APP" >&2
    echo "  To restore manually:" >&2
    echo "    mv \"$RECOVERY_APP\" \"$INSTALL_PATH\"" >&2
    echo "    \"$LSREGISTER\" -f \"$INSTALL_PATH\"" >&2
  fi
  if [[ -n "$QUARANTINE_APP" && -e "$QUARANTINE_APP" ]]; then
    echo "  Failed new bundle quarantined at: $QUARANTINE_APP" >&2
  fi
  if [[ -n "$TX_DIR" && -d "$TX_DIR" ]]; then
    echo "  Transaction directory retained at: $TX_DIR" >&2
  fi
}

release_lock() {
  if [[ "$LOCK_ACQUIRED" -eq 1 && -d "$LOCK_DIR" ]]; then
    "$RM_BIN" -rf "$LOCK_DIR" 2>/dev/null || true
    LOCK_ACQUIRED=0
  fi
}

on_signal() {
  local sig="$1"
  INTERRUPTED_SIGNAL="$sig"
  echo "Interrupted by SIG$sig during phase: $PHASE" >&2
  if [[ "$sig" == "INT" ]]; then
    exit 130
  else
    exit 143
  fi
}

on_exit() {
  local exit_code=$?
  set +e

  if [[ "$exit_code" -eq 0 && "$PHASE" == "complete" ]]; then
    if [[ -n "$TX_DIR" && -d "$TX_DIR" ]]; then
      "$RM_BIN" -rf "$TX_DIR" 2>/dev/null || true
    fi
    release_lock
    exit 0
  fi

  case "$PHASE" in
    init|staging)
      if [[ -n "$RECOVERY_APP" && -d "$RECOVERY_APP" ]]; then
        echo "Preserving recovery bundle found at $RECOVERY_APP." >&2
        print_manual_recovery
      elif [[ -n "$TX_DIR" && -d "$TX_DIR" ]]; then
        "$RM_BIN" -rf "$TX_DIR" 2>/dev/null || true
      fi
      ;;
    registered)
      echo "Installed and registered $INSTALL_PATH, but the launch request failed." >&2
      if [[ "$HAD_OLD_APP" -eq 1 && -d "$RECOVERY_APP" ]]; then
        echo "Keeping previous bundle at $RECOVERY_APP instead of swapping under a possibly started process." >&2
        print_manual_recovery
      elif [[ -n "$TX_DIR" && -d "$TX_DIR" ]]; then
        "$RM_BIN" -rf "$TX_DIR" 2>/dev/null || true
      fi
      ;;
    old_preserved|new_placed|final_verified)
      if [[ -n "$INTERRUPTED_SIGNAL" ]]; then
        echo "Swap interrupted ($INTERRUPTED_SIGNAL) in phase '$PHASE'; preserving transaction state without deleting recovery copy." >&2
        print_manual_recovery
      else
        local rollback_ok=1
        local keep_tx=0

        if [[ "$PHASE" == "new_placed" || "$PHASE" == "final_verified" ]]; then
          if [[ -e "$INSTALL_PATH" || -L "$INSTALL_PATH" ]]; then
            mkdir -p "$QUARANTINE_DIR" 2>/dev/null
            if ! "$MV_BIN" "$INSTALL_PATH" "$QUARANTINE_APP"; then
              echo "Rollback failed: could not quarantine failed new bundle from $INSTALL_PATH." >&2
              rollback_ok=0
              keep_tx=1
            else
              echo "Quarantined failed new bundle at: $QUARANTINE_APP" >&2
            fi
          fi
        fi

        if [[ "$HAD_OLD_APP" -eq 1 ]]; then
          if [[ "$rollback_ok" -eq 1 ]]; then
            if [[ -e "$INSTALL_PATH" || -L "$INSTALL_PATH" ]]; then
              echo "Rollback refused: unexpected item present at $INSTALL_PATH." >&2
              rollback_ok=0
              keep_tx=1
            elif [[ ! -d "$RECOVERY_APP" ]]; then
              echo "Rollback failed: recovery bundle missing at $RECOVERY_APP." >&2
              rollback_ok=0
              keep_tx=1
            elif ! "$MV_BIN" "$RECOVERY_APP" "$INSTALL_PATH"; then
              echo "Rollback failed: could not restore $RECOVERY_APP to $INSTALL_PATH." >&2
              rollback_ok=0
              keep_tx=1
            else
              if ! "$LSREGISTER" -f "$INSTALL_PATH"; then
                echo "Rollback warning: restored $INSTALL_PATH, but LaunchServices re-registration failed." >&2
                rollback_ok=0
                keep_tx=1
              else
                echo "Rolled back: restored previous Tucked Testing bundle to $INSTALL_PATH and re-registered it." >&2
              fi
            fi
          fi
        else
          echo "First install failed; no previous Tucked Testing bundle to restore." >&2
          if [[ -n "$QUARANTINE_APP" && -e "$QUARANTINE_APP" ]]; then
            keep_tx=1
          fi
        fi

        if [[ "$rollback_ok" -eq 0 || "$keep_tx" -eq 1 ]]; then
          print_manual_recovery
        elif [[ -n "$TX_DIR" && -d "$TX_DIR" ]]; then
          "$RM_BIN" -rf "$TX_DIR" 2>/dev/null || true
        fi
      fi
      ;;
  esac

  release_lock
  exit "$exit_code"
}

trap 'on_signal INT' INT
trap 'on_signal TERM' TERM
trap 'on_exit' EXIT

validate_applications_dir() {
  if [[ -z "${HOME:-}" || "$HOME" != /* || -L "$HOME" || ! -d "$HOME" ]]; then
    die "Refusing invalid or symlinked HOME directory: '${HOME:-}'."
  fi

  local home_real
  home_real="$(cd -P "$HOME" && pwd -P)" || die "Could not resolve HOME directory: $HOME"

  if [[ -L "$APPLICATIONS_DIR" ]]; then
    die "Refusing symlinked Applications directory at $APPLICATIONS_DIR."
  fi
  if [[ -e "$APPLICATIONS_DIR" && ! -d "$APPLICATIONS_DIR" ]]; then
    die "Refusing non-directory at $APPLICATIONS_DIR."
  fi
  mkdir -p "$APPLICATIONS_DIR"

  local apps_real
  apps_real="$(cd -P "$APPLICATIONS_DIR" && pwd -P)" || die "Could not resolve $APPLICATIONS_DIR"
  if [[ "$apps_real" != "$home_real/Applications" || "$apps_real" == "/Applications" ]]; then
    die "Refusing Applications directory resolving to unexpected path: $apps_real (expected $home_real/Applications)."
  fi
}

acquire_lock() {
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    local existing_pid=""
    if [[ -f "$LOCK_DIR/pid" ]]; then
      existing_pid="$(cat "$LOCK_DIR/pid" 2>/dev/null || true)"
    fi
    die "Another Tucked Testing install is already running (lock: $LOCK_DIR${existing_pid:+, pid: $existing_pid})."
  fi
  LOCK_ACQUIRED=1
  printf '%s\n' "$$" > "$LOCK_DIR/pid"
}

check_no_unfinished_transactions() {
  local found=()
  local entry
  for entry in "$TX_PREFIX"*; do
    if [[ -e "$entry" || -L "$entry" ]]; then
      found+=("$entry")
    fi
  done
  if [[ "${#found[@]}" -gt 0 ]]; then
    echo "Refusing to proceed: unfinished Tucked Testing install transaction(s) found:" >&2
    for entry in "${found[@]}"; do
      echo "  - $entry" >&2
      if [[ -d "$entry/previous/$APP_NAME.app" ]]; then
        echo "    Recovery bundle: $entry/previous/$APP_NAME.app" >&2
      fi
      if [[ -d "$entry/failed-new/$APP_NAME.app" ]]; then
        echo "    Quarantined bundle: $entry/failed-new/$APP_NAME.app" >&2
      fi
    done
    echo "Inspect and recover or remove the transaction directory manually before retrying." >&2
    exit 1
  fi
}

plist_extract_file() {
  local keypath="$1" file="$2"
  "$PLUTIL_BIN" -extract "$keypath" raw "$file" 2>/dev/null
}

plist_has_key_file() {
  local keypath="$1" file="$2"
  "$PLUTIL_BIN" -extract "$keypath" raw "$file" >/dev/null 2>&1
}

plist_array_contains_file() {
  local keypath="$1" expected="$2" file="$3"
  local count i val
  count="$(plist_extract_file "$keypath" "$file")" || return 1
  case "$count" in
    ''|*[!0-9]*) return 1 ;;
  esac
  i=0
  while [[ "$i" -lt "$count" ]]; do
    val="$(plist_extract_file "$keypath.$i" "$file")" || return 1
    if [[ "$val" == "$expected" ]]; then
      return 0
    fi
    i=$((i + 1))
  done
  return 1
}

plist_array_exact_single_file() {
  local keypath="$1" expected="$2" file="$3"
  local count val
  count="$(plist_extract_file "$keypath" "$file")" || return 1
  if [[ "$count" != "1" ]]; then
    return 1
  fi
  val="$(plist_extract_file "$keypath.0" "$file")" || return 1
  [[ "$val" == "$expected" ]]
}

check_destination_state() {
  if [[ -L "$INSTALL_PATH" ]]; then
    die "Refusing symlink destination at $INSTALL_PATH."
  fi
  if [[ -e "$INSTALL_PATH" ]]; then
    if [[ ! -d "$INSTALL_PATH" ]]; then
      die "Refusing non-directory destination at $INSTALL_PATH."
    fi
    local plist="$INSTALL_PATH/Contents/Info.plist"
    if [[ -L "$plist" || ! -f "$plist" ]]; then
      die "Refusing unexpected directory without valid Info.plist at $INSTALL_PATH."
    fi
    local actual_id
    actual_id="$(plist_extract_file CFBundleIdentifier "$plist" || true)"
    if [[ "$actual_id" != "$BUNDLE_ID" ]]; then
      die "Refusing unexpected bundle at $INSTALL_PATH (found '${actual_id:-<missing>}', expected '$BUNDLE_ID')."
    fi
  fi
}

check_not_running() {
  if "$PGREP_BIN" -x "$APP_NAME" >/dev/null 2>&1; then
    die "Quit Tucked Testing before reinstalling. Leave Tucked running."
  fi
}

verify_bundle_id() {
  local path="$1" expected="$2"
  if [[ -L "$path" || ! -d "$path" ]]; then
    die "Refusing missing or symlinked bundle at $path."
  fi
  local plist="$path/Contents/Info.plist"
  if [[ -L "$plist" || ! -f "$plist" ]]; then
    die "Refusing bundle without valid Contents/Info.plist at $path."
  fi
  local actual
  actual="$(plist_extract_file CFBundleIdentifier "$plist" || true)"
  if [[ "$actual" != "$expected" ]]; then
    die "Refusing unexpected bundle identifier at $path (found '${actual:-<missing>}', expected '$expected')."
  fi
}

verify_testing_url_schemes() {
  local plist="$1"
  local type_count i scheme_count j scheme found_expected=0
  type_count="$(plist_extract_file CFBundleURLTypes "$plist" || true)"
  case "$type_count" in
    ''|*[!0-9]*) die "Missing CFBundleURLTypes in $plist." ;;
  esac
  if [[ "$type_count" -eq 0 ]]; then
    die "Empty CFBundleURLTypes in $plist."
  fi
  i=0
  while [[ "$i" -lt "$type_count" ]]; do
    scheme_count="$(plist_extract_file "CFBundleURLTypes.$i.CFBundleURLSchemes" "$plist" || true)"
    case "$scheme_count" in
      ''|*[!0-9]*) die "Missing CFBundleURLSchemes in $plist (entry $i)." ;;
    esac
    j=0
    while [[ "$j" -lt "$scheme_count" ]]; do
      scheme="$(plist_extract_file "CFBundleURLTypes.$i.CFBundleURLSchemes.$j" "$plist" || true)"
      if [[ "$scheme" != "$EXPECTED_SCHEME" ]]; then
        die "Refusing unexpected URL scheme '$scheme' in $plist (expected only '$EXPECTED_SCHEME')."
      fi
      found_expected=1
      j=$((j + 1))
    done
    i=$((i + 1))
  done
  if [[ "$found_expected" -ne 1 ]]; then
    die "Expected URL scheme '$EXPECTED_SCHEME' not found in $plist."
  fi
}

verify_signed_component() {
  local target="$1"
  local expected_id="$2"
  local expect_cloudkit="$3" # yes|no

  local sig_info
  if ! sig_info="$("$CODESIGN_BIN" -dvv "$target" 2>&1)"; then
    die "Failed to inspect code signature for $target."
  fi

  local team_id
  team_id="$(printf '%s\n' "$sig_info" | sed -n 's/^TeamIdentifier=//p' | head -n 1)"
  if [[ "$team_id" != "$EXPECTED_TEAM_ID" ]]; then
    die "Refusing unexpected signing team '$team_id' for $target (expected '$EXPECTED_TEAM_ID')."
  fi

  if ! printf '%s\n' "$sig_info" | grep -q '^Authority=Apple Development:'; then
    die "Refusing non-Development signing authority for $target."
  fi

  local ent_file="$TX_DIR/entitlements.plist"
  if ! "$CODESIGN_BIN" -d --entitlements - --xml "$target" 2>/dev/null > "$ent_file" || [[ ! -s "$ent_file" ]]; then
    die "Failed to extract signed entitlements for $target."
  fi

  local ent_team ent_app_id get_task_allow
  ent_team="$(plist_extract_file 'com\.apple\.developer\.team-identifier' "$ent_file" || true)"
  if [[ "$ent_team" != "$EXPECTED_TEAM_ID" ]]; then
    die "Refusing entitlement team-identifier '$ent_team' for $target (expected '$EXPECTED_TEAM_ID')."
  fi

  ent_app_id="$(plist_extract_file 'com\.apple\.application-identifier' "$ent_file" || true)"
  if [[ "$ent_app_id" != "$EXPECTED_TEAM_ID.$expected_id" ]]; then
    die "Refusing entitlement application-identifier '$ent_app_id' for $target (expected '$EXPECTED_TEAM_ID.$expected_id')."
  fi

  if ! plist_array_exact_single_file 'com\.apple\.security\.application-groups' "$EXPECTED_APP_GROUP" "$ent_file"; then
    die "Refusing unexpected application-groups entitlement for $target (expected only '$EXPECTED_APP_GROUP')."
  fi

  get_task_allow="$(plist_extract_file 'com\.apple\.security\.get-task-allow' "$ent_file" || true)"
  if [[ "$get_task_allow" != "true" ]]; then
    die "Refusing signed component without get-task-allow=true at $target."
  fi

  if [[ "$expect_cloudkit" == "yes" ]]; then
    if ! plist_array_exact_single_file 'com\.apple\.developer\.icloud-container-identifiers' "$EXPECTED_CLOUDKIT_CONTAINER" "$ent_file"; then
      die "Refusing unexpected CloudKit container entitlement for $target (expected '$EXPECTED_CLOUDKIT_CONTAINER')."
    fi
    if ! plist_array_contains_file 'com\.apple\.developer\.icloud-services' "CloudKit" "$ent_file"; then
      die "Refusing component without CloudKit service entitlement at $target."
    fi
    if plist_has_key_file 'com\.apple\.developer\.icloud-container-environment' "$ent_file"; then
      local ck_env
      ck_env="$(plist_extract_file 'com\.apple\.developer\.icloud-container-environment' "$ent_file" || true)"
      if [[ "$ck_env" != "Development" ]]; then
        die "Refusing non-Development CloudKit environment entitlement '$ck_env' for $target."
      fi
    fi

    # Verify effective CloudKit Development environment from the embedded provisioning profile.
    local profile_path="$target/Contents/embedded.provisionprofile"
    if [[ -L "$profile_path" || ! -f "$profile_path" ]]; then
      die "Missing embedded provisioning profile at $profile_path."
    fi
    local profile_file="$TX_DIR/profile.plist"
    local profile_ent_file="$TX_DIR/profile-entitlements.plist"
    if ! "$SECURITY_BIN" cms -D -i "$profile_path" 2>/dev/null > "$profile_file" || [[ ! -s "$profile_file" ]]; then
      die "Failed to decode embedded provisioning profile at $profile_path."
    fi
    if ! "$PLUTIL_BIN" -extract Entitlements xml1 -o "$profile_ent_file" "$profile_file" 2>/dev/null; then
      die "Failed to extract Entitlements from provisioning profile at $profile_path."
    fi

    local prof_team prof_app_id prof_env_str
    prof_team="$(plist_extract_file 'com\.apple\.developer\.team-identifier' "$profile_ent_file" || true)"
    if [[ "$prof_team" != "$EXPECTED_TEAM_ID" ]]; then
      die "Refusing provisioning profile team '$prof_team' at $profile_path."
    fi
    prof_app_id="$(plist_extract_file 'com\.apple\.application-identifier' "$profile_ent_file" || true)"
    if [[ "$prof_app_id" != "$EXPECTED_TEAM_ID.$expected_id" ]]; then
      die "Refusing provisioning profile application-identifier '$prof_app_id' at $profile_path."
    fi

    prof_env_str="$(plist_extract_file 'com\.apple\.developer\.icloud-container-environment' "$profile_ent_file" || true)"
    if [[ "$prof_env_str" != "Development" ]] && ! plist_array_contains_file 'com\.apple\.developer\.icloud-container-environment' "Development" "$profile_ent_file"; then
      die "Refusing provisioning profile without Development CloudKit environment at $profile_path."
    fi
    if ! plist_array_contains_file 'com\.apple\.developer\.icloud-container-development-container-identifiers' "$EXPECTED_CLOUDKIT_CONTAINER" "$profile_ent_file"; then
      die "Refusing provisioning profile without Development CloudKit container '$EXPECTED_CLOUDKIT_CONTAINER' at $profile_path."
    fi
    if ! plist_array_contains_file 'com\.apple\.developer\.icloud-container-identifiers' "$EXPECTED_CLOUDKIT_CONTAINER" "$profile_ent_file"; then
      die "Refusing provisioning profile without CloudKit container '$EXPECTED_CLOUDKIT_CONTAINER' at $profile_path."
    fi
  else
    if plist_has_key_file 'com\.apple\.developer\.icloud-container-identifiers' "$ent_file" \
      || plist_has_key_file 'com\.apple\.developer\.icloud-services' "$ent_file" \
      || plist_has_key_file 'com\.apple\.developer\.icloud-container-environment' "$ent_file"; then
      die "Refusing widget extension with CloudKit entitlements at $target."
    fi
  fi
}

verify_mac_bundle() {
  local app_path="$1"
  local share_path="$app_path/Contents/PlugIns/BookmarkShareExtension.appex"
  local widget_path="$app_path/Contents/PlugIns/TuckedWidgetsExtension.appex"

  verify_bundle_id "$app_path" "$BUNDLE_ID"
  verify_testing_url_schemes "$app_path/Contents/Info.plist"
  verify_bundle_id "$share_path" "$SHARE_BUNDLE_ID"
  verify_bundle_id "$widget_path" "$WIDGET_BUNDLE_ID"

  if ! "$CODESIGN_BIN" --verify --deep --strict "$app_path"; then
    die "Code signature verification failed for $app_path."
  fi

  verify_signed_component "$app_path" "$BUNDLE_ID" "yes"
  verify_signed_component "$share_path" "$SHARE_BUNDLE_ID" "yes"
  verify_signed_component "$widget_path" "$WIDGET_BUNDLE_ID" "no"
}

validate_applications_dir
acquire_lock
check_no_unfinished_transactions
check_destination_state
check_not_running

TX_DIR="$(mktemp -d "${TX_PREFIX}XXXXXXXX")"
chmod 700 "$TX_DIR"
STAGED_APP="$TX_DIR/staged/$APP_NAME.app"
RECOVERY_DIR="$TX_DIR/previous"
RECOVERY_APP="$RECOVERY_DIR/$APP_NAME.app"
QUARANTINE_DIR="$TX_DIR/failed-new"
QUARANTINE_APP="$QUARANTINE_DIR/$APP_NAME.app"
PHASE="staging"

"$XCODEBUILD_BIN" build -project BookmarkCollections.xcodeproj -scheme BookmarkCollections \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA_PATH" -allowProvisioningUpdates

verify_mac_bundle "$BUILT_APP"

mkdir -p "$TX_DIR/staged"
"$DITTO_BIN" "$BUILT_APP" "$STAGED_APP"
verify_mac_bundle "$STAGED_APP"

# Recheck destination identity/type and running process immediately before swapping.
check_destination_state
check_not_running

if [[ -e "$INSTALL_PATH" ]]; then
  mkdir -p "$RECOVERY_DIR"
  "$MV_BIN" "$INSTALL_PATH" "$RECOVERY_APP"
  if [[ -e "$INSTALL_PATH" || -L "$INSTALL_PATH" || ! -d "$RECOVERY_APP" ]]; then
    die "Failed to preserve previous bundle from $INSTALL_PATH to $RECOVERY_APP."
  fi
  HAD_OLD_APP=1
  PHASE="old_preserved"
fi

if [[ -e "$INSTALL_PATH" || -L "$INSTALL_PATH" ]]; then
  die "Refusing placement: destination unexpectedly reappeared at $INSTALL_PATH."
fi

"$MV_BIN" "$STAGED_APP" "$INSTALL_PATH"
if [[ -L "$INSTALL_PATH" || ! -d "$INSTALL_PATH" ]]; then
  die "Failed to place staged bundle at $INSTALL_PATH."
fi
PHASE="new_placed"

verify_mac_bundle "$INSTALL_PATH"
PHASE="final_verified"

if ! "$LSREGISTER" -u "$BUILT_APP"; then
  echo "Warning: could not unregister build product at $BUILT_APP" >&2
fi
"$LSREGISTER" -f "$INSTALL_PATH"
PHASE="registered"

if ! "$OPEN_BIN" "$INSTALL_PATH"; then
  exit 1
fi
PHASE="complete"

"$RM_BIN" -rf "$TX_DIR"
echo "Installed and launched $INSTALL_PATH"
