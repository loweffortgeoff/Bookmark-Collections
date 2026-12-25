#!/bin/bash
# Builds and installs Tucked (BookmarkCollections) to the Mac, iPhone, and iPad
# for Development sync checks. Mac Debug uses Tucked Testing. iOS keeps
# the existing identifier and can replace an installed copy.

# Unlock the iPhone and iPad before running this — devicectl cannot install
# or launch on a locked device.

set -uo pipefail

PROJECT_DIR="${TUCKED_TEST_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

PROJECT="BookmarkCollections.xcodeproj"
SCHEME="BookmarkCollections"
APP_NAME="Tucked"
BUNDLE_ID="com.loweffortapps.BookmarkCollections"
SHARE_BUNDLE_ID="$BUNDLE_ID.ShareExtension"
WIDGET_BUNDLE_ID="$BUNDLE_ID.TuckedWidgets"
EXPECTED_SCHEME="com.loweffortapps.tucked"
EXPECTED_APP_GROUP="group.com.loweffortapps.BookmarkCollections"
EXPECTED_CLOUDKIT_CONTAINER="iCloud.com.loweffortapps.BookmarkCollections"
EXPECTED_TEAM_ID="2R5TZD4XAH"

CONFIGURATION="${CONFIGURATION:-Debug}"
DERIVED_DATA_PATH="build/DerivedData.noindex"  # .noindex: hidden from Spotlight

IPHONE_NAME="Geoffrey's iPhone"
IPHONE_UDID="00008150-00066D092EF8401C"

IPAD_NAME="Geoffrey's iPad Pro"
IPAD_UDID="00008142-001471181E47801C"

# Test-only command seams; production defaults remain fixed.
MAC_INSTALLER="${TUCKED_TEST_INSTALL_MAC:-$PROJECT_DIR/scripts/install-mac.sh}"
XCODEBUILD_BIN="${TUCKED_TEST_XCODEBUILD:-xcodebuild}"
XCRUN_BIN="${TUCKED_TEST_XCRUN:-xcrun}"
CODESIGN_BIN="${TUCKED_TEST_CODESIGN:-codesign}"
SECURITY_BIN="${TUCKED_TEST_SECURITY:-security}"
PLUTIL_BIN="${TUCKED_TEST_PLUTIL:-plutil}"

CONFIRMED_IOS_REPLACE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --confirm-ios-replace|--yes)
      CONFIRMED_IOS_REPLACE=1
      shift
      ;;
    -h|--help)
      echo "Usage: scripts/install-all-devices.sh [--confirm-ios-replace]"
      echo "  Builds and installs Mac Debug (Tucked Testing) plus iOS Debug to configured devices."
      echo "  For Mac-only testing without touching iOS devices, run scripts/install-mac.sh."
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: scripts/install-all-devices.sh [--confirm-ios-replace]" >&2
      exit 1
      ;;
  esac
done

if [[ "$CONFIGURATION" != "Debug" ]]; then
  echo "Use Debug for multi-device testing. Use Archive for distribution." >&2
  exit 1
fi

if [[ ! -d "$PROJECT_DIR" ]]; then
  echo "Project directory not found: $PROJECT_DIR" >&2
  exit 1
fi
cd "$PROJECT_DIR" || exit 1

if [[ ! -e "$PROJECT" ]]; then
  echo "Xcode project not found at $PROJECT_DIR/$PROJECT" >&2
  exit 1
fi

if [[ ! -x "$MAC_INSTALLER" ]]; then
  echo "Mac installer script not found or not executable: $MAC_INSTALLER" >&2
  exit 1
fi

if [[ -z "$IPHONE_UDID" || -z "$IPAD_UDID" ]]; then
  echo "Configured iOS device UDIDs must be non-empty." >&2
  exit 1
fi

TMP_VERIFY_DIR=""
cleanup() {
  if [[ -n "$TMP_VERIFY_DIR" && -d "$TMP_VERIFY_DIR" ]]; then
    rm -rf "$TMP_VERIFY_DIR" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if [[ "$CONFIRMED_IOS_REPLACE" -ne 1 ]]; then
  echo "WARNING: iOS Debug uses '$BUNDLE_ID' and will replace any matching existing Tucked app"
  echo "         (including App Store or TestFlight builds if permitted by iOS) on:"
  echo "         - $IPHONE_NAME ($IPHONE_UDID)"
  echo "         - $IPAD_NAME ($IPAD_UDID)"
  echo "         Make sure both devices are unlocked. For Mac-only installs, use scripts/install-mac.sh."
  printf "Type 'yes' to continue: "
  confirmation=""
  if ! IFS= read -r confirmation; then
    echo >&2
    echo "Confirmation aborted (EOF or read error). No actions taken." >&2
    exit 1
  fi
  if [[ "$confirmation" != "yes" ]]; then
    echo "Confirmation declined ('$confirmation'). No actions taken." >&2
    exit 1
  fi
fi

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

verify_ios_bundle_id() {
  local path="$1" expected="$2"
  if [[ -L "$path" || ! -d "$path" ]]; then
    echo "Refusing missing or symlinked iOS bundle at $path." >&2
    return 1
  fi
  local plist="$path/Info.plist"
  if [[ -L "$plist" || ! -f "$plist" ]]; then
    echo "Refusing iOS bundle without valid Info.plist at $path." >&2
    return 1
  fi
  local actual
  actual="$(plist_extract_file CFBundleIdentifier "$plist" || true)"
  if [[ "$actual" != "$expected" ]]; then
    echo "Refusing unexpected iOS bundle identifier at $path (found '${actual:-<missing>}', expected '$expected')." >&2
    return 1
  fi
  return 0
}

verify_ios_url_schemes() {
  local plist="$1"
  local type_count i scheme_count j scheme found_expected=0
  type_count="$(plist_extract_file CFBundleURLTypes "$plist" || true)"
  case "$type_count" in
    ''|*[!0-9]*)
      echo "Missing CFBundleURLTypes in $plist." >&2
      return 1
      ;;
  esac
  if [[ "$type_count" -eq 0 ]]; then
    echo "Empty CFBundleURLTypes in $plist." >&2
    return 1
  fi
  i=0
  while [[ "$i" -lt "$type_count" ]]; do
    scheme_count="$(plist_extract_file "CFBundleURLTypes.$i.CFBundleURLSchemes" "$plist" || true)"
    case "$scheme_count" in
      ''|*[!0-9]*)
        echo "Missing CFBundleURLSchemes in $plist (entry $i)." >&2
        return 1
        ;;
    esac
    j=0
    while [[ "$j" -lt "$scheme_count" ]]; do
      scheme="$(plist_extract_file "CFBundleURLTypes.$i.CFBundleURLSchemes.$j" "$plist" || true)"
      if [[ "$scheme" != "$EXPECTED_SCHEME" ]]; then
        echo "Refusing unexpected iOS URL scheme '$scheme' in $plist (expected only '$EXPECTED_SCHEME')." >&2
        return 1
      fi
      found_expected=1
      j=$((j + 1))
    done
    i=$((i + 1))
  done
  if [[ "$found_expected" -ne 1 ]]; then
    echo "Expected iOS URL scheme '$EXPECTED_SCHEME' not found in $plist." >&2
    return 1
  fi
  return 0
}

verify_ios_signed_component() {
  local target="$1"
  local expected_id="$2"
  local expect_cloudkit="$3" # yes|no

  local sig_info
  if ! sig_info="$("$CODESIGN_BIN" -dvv "$target" 2>&1)"; then
    echo "Failed to inspect iOS code signature for $target." >&2
    return 1
  fi

  local team_id
  team_id="$(printf '%s\n' "$sig_info" | sed -n 's/^TeamIdentifier=//p' | head -n 1)"
  if [[ "$team_id" != "$EXPECTED_TEAM_ID" ]]; then
    echo "Refusing unexpected iOS signing team '$team_id' for $target (expected '$EXPECTED_TEAM_ID')." >&2
    return 1
  fi

  if ! printf '%s\n' "$sig_info" | grep -q '^Authority=Apple Development:'; then
    echo "Refusing non-Development iOS signing authority for $target." >&2
    return 1
  fi

  local ent_file="$TMP_VERIFY_DIR/entitlements.plist"
  if ! "$CODESIGN_BIN" -d --entitlements - --xml "$target" 2>/dev/null > "$ent_file" || [[ ! -s "$ent_file" ]]; then
    echo "Failed to extract signed entitlements for $target." >&2
    return 1
  fi

  local ent_team ent_app_id get_task_allow
  ent_team="$(plist_extract_file 'com\.apple\.developer\.team-identifier' "$ent_file" || true)"
  if [[ "$ent_team" != "$EXPECTED_TEAM_ID" ]]; then
    echo "Refusing iOS entitlement team-identifier '$ent_team' for $target (expected '$EXPECTED_TEAM_ID')." >&2
    return 1
  fi

  ent_app_id="$(plist_extract_file 'application-identifier' "$ent_file" || true)"
  if [[ "$ent_app_id" != "$EXPECTED_TEAM_ID.$expected_id" ]]; then
    echo "Refusing iOS entitlement application-identifier '$ent_app_id' for $target (expected '$EXPECTED_TEAM_ID.$expected_id')." >&2
    return 1
  fi

  if ! plist_array_exact_single_file 'com\.apple\.security\.application-groups' "$EXPECTED_APP_GROUP" "$ent_file"; then
    echo "Refusing unexpected iOS application-groups entitlement for $target (expected only '$EXPECTED_APP_GROUP')." >&2
    return 1
  fi

  get_task_allow="$(plist_extract_file 'get-task-allow' "$ent_file" || true)"
  if [[ "$get_task_allow" != "true" ]]; then
    echo "Refusing iOS signed component without get-task-allow=true at $target." >&2
    return 1
  fi

  if [[ "$expect_cloudkit" == "yes" ]]; then
    if ! plist_array_exact_single_file 'com\.apple\.developer\.icloud-container-identifiers' "$EXPECTED_CLOUDKIT_CONTAINER" "$ent_file"; then
      echo "Refusing unexpected iOS CloudKit container entitlement for $target (expected '$EXPECTED_CLOUDKIT_CONTAINER')." >&2
      return 1
    fi
    if ! plist_array_contains_file 'com\.apple\.developer\.icloud-services' "CloudKit" "$ent_file"; then
      echo "Refusing iOS component without CloudKit service entitlement at $target." >&2
      return 1
    fi
    if plist_has_key_file 'com\.apple\.developer\.icloud-container-environment' "$ent_file"; then
      local ck_env
      ck_env="$(plist_extract_file 'com\.apple\.developer\.icloud-container-environment' "$ent_file" || true)"
      if [[ "$ck_env" != "Development" ]]; then
        echo "Refusing non-Development iOS CloudKit environment entitlement '$ck_env' for $target." >&2
        return 1
      fi
    fi

    local profile_path="$target/embedded.mobileprovision"
    if [[ -L "$profile_path" || ! -f "$profile_path" ]]; then
      echo "Missing embedded iOS provisioning profile at $profile_path." >&2
      return 1
    fi
    local profile_file="$TMP_VERIFY_DIR/profile.plist"
    local profile_ent_file="$TMP_VERIFY_DIR/profile-entitlements.plist"
    if ! "$SECURITY_BIN" cms -D -i "$profile_path" 2>/dev/null > "$profile_file" || [[ ! -s "$profile_file" ]]; then
      echo "Failed to decode embedded iOS provisioning profile at $profile_path." >&2
      return 1
    fi
    if ! "$PLUTIL_BIN" -extract Entitlements xml1 -o "$profile_ent_file" "$profile_file" 2>/dev/null; then
      echo "Failed to extract Entitlements from iOS provisioning profile at $profile_path." >&2
      return 1
    fi

    local prof_team prof_app_id prof_env_str
    prof_team="$(plist_extract_file 'com\.apple\.developer\.team-identifier' "$profile_ent_file" || true)"
    if [[ "$prof_team" != "$EXPECTED_TEAM_ID" ]]; then
      echo "Refusing iOS provisioning profile team '$prof_team' at $profile_path." >&2
      return 1
    fi
    prof_app_id="$(plist_extract_file 'application-identifier' "$profile_ent_file" || true)"
    if [[ "$prof_app_id" != "$EXPECTED_TEAM_ID.$expected_id" ]]; then
      echo "Refusing iOS provisioning profile application-identifier '$prof_app_id' at $profile_path." >&2
      return 1
    fi

    prof_env_str="$(plist_extract_file 'com\.apple\.developer\.icloud-container-environment' "$profile_ent_file" || true)"
    if [[ "$prof_env_str" != "Development" ]] && ! plist_array_contains_file 'com\.apple\.developer\.icloud-container-environment' "Development" "$profile_ent_file"; then
      echo "Refusing iOS provisioning profile without Development CloudKit environment at $profile_path." >&2
      return 1
    fi
    if ! plist_array_contains_file 'com\.apple\.developer\.icloud-container-development-container-identifiers' "$EXPECTED_CLOUDKIT_CONTAINER" "$profile_ent_file"; then
      echo "Refusing iOS provisioning profile without Development CloudKit container '$EXPECTED_CLOUDKIT_CONTAINER' at $profile_path." >&2
      return 1
    fi
    if ! plist_array_contains_file 'com\.apple\.developer\.icloud-container-identifiers' "$EXPECTED_CLOUDKIT_CONTAINER" "$profile_ent_file"; then
      echo "Refusing iOS provisioning profile without CloudKit container '$EXPECTED_CLOUDKIT_CONTAINER' at $profile_path." >&2
      return 1
    fi
  else
    if plist_has_key_file 'com\.apple\.developer\.icloud-container-identifiers' "$ent_file" \
      || plist_has_key_file 'com\.apple\.developer\.icloud-services' "$ent_file" \
      || plist_has_key_file 'com\.apple\.developer\.icloud-container-environment' "$ent_file"; then
      echo "Refusing iOS widget extension with CloudKit entitlements at $target." >&2
      return 1
    fi
  fi

  return 0
}

verify_ios_bundle() {
  local app_path="$1"
  local share_path="$app_path/PlugIns/BookmarkShareExtension.appex"
  local widget_path="$app_path/PlugIns/TuckedWidgetsExtension.appex"

  if [[ -z "$TMP_VERIFY_DIR" ]]; then
    TMP_VERIFY_DIR="$(mktemp -d)" || return 1
  fi

  verify_ios_bundle_id "$app_path" "$BUNDLE_ID" || return 1
  verify_ios_url_schemes "$app_path/Info.plist" || return 1
  verify_ios_bundle_id "$share_path" "$SHARE_BUNDLE_ID" || return 1
  verify_ios_bundle_id "$widget_path" "$WIDGET_BUNDLE_ID" || return 1

  if ! "$CODESIGN_BIN" --verify --deep --strict "$app_path"; then
    echo "iOS code signature verification failed for $app_path." >&2
    return 1
  fi

  verify_ios_signed_component "$app_path" "$BUNDLE_ID" "yes" || return 1
  verify_ios_signed_component "$share_path" "$SHARE_BUNDLE_ID" "yes" || return 1
  verify_ios_signed_component "$widget_path" "$WIDGET_BUNDLE_ID" "no" || return 1
  return 0
}

install_and_launch() {
  local device_name="$1"
  local device_udid="$2"
  local app_path="$3"

  echo "== Installing to $device_name ($device_udid) =="
  if ! "$XCRUN_BIN" devicectl device install app --device "$device_udid" "$app_path"; then
    echo "Install failed on $device_name ($device_udid); skipping launch." >&2
    return 1
  fi

  echo "== Launching on $device_name ($device_udid) =="
  if ! "$XCRUN_BIN" devicectl device process launch --device "$device_udid" "$BUNDLE_ID"; then
    echo "Installed on $device_name ($device_udid), but launch failed." >&2
    return 2
  fi

  return 0
}

MAC_OK=0
IPHONE_OK=0
IPAD_OK=0

MAC_STATUS="not attempted"
IPHONE_STATUS="not attempted"
IPAD_STATUS="not attempted"

echo "== Building and installing macOS =="
if "$MAC_INSTALLER"; then
  MAC_OK=1
  MAC_STATUS="installed and launched"
else
  MAC_OK=0
  MAC_STATUS="failed"
fi

echo "== Building iOS (generic device) =="
if "$XCODEBUILD_BIN" build \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -destination 'generic/platform=iOS' \
    -allowProvisioningUpdates \
    -derivedDataPath "$DERIVED_DATA_PATH"; then
  IOS_APP_PATH="$DERIVED_DATA_PATH/Build/Products/$CONFIGURATION-iphoneos/$APP_NAME.app"

  echo "== Verifying signed iOS artifact =="
  if verify_ios_bundle "$IOS_APP_PATH"; then
    install_and_launch "$IPHONE_NAME" "$IPHONE_UDID" "$IOS_APP_PATH"
    iphone_rc=$?
    case "$iphone_rc" in
      0)
        IPHONE_OK=1
        IPHONE_STATUS="installed and launched"
        ;;
      1)
        IPHONE_OK=0
        IPHONE_STATUS="install failed"
        ;;
      2)
        IPHONE_OK=0
        IPHONE_STATUS="installed, launch failed"
        ;;
      *)
        IPHONE_OK=0
        IPHONE_STATUS="failed"
        ;;
    esac

    install_and_launch "$IPAD_NAME" "$IPAD_UDID" "$IOS_APP_PATH"
    ipad_rc=$?
    case "$ipad_rc" in
      0)
        IPAD_OK=1
        IPAD_STATUS="installed and launched"
        ;;
      1)
        IPAD_OK=0
        IPAD_STATUS="install failed"
        ;;
      2)
        IPAD_OK=0
        IPAD_STATUS="installed, launch failed"
        ;;
      *)
        IPAD_OK=0
        IPAD_STATUS="failed"
        ;;
    esac
  else
    IPHONE_OK=0
    IPAD_OK=0
    IPHONE_STATUS="validation failed (not attempted)"
    IPAD_STATUS="validation failed (not attempted)"
  fi
else
  IPHONE_OK=0
  IPAD_OK=0
  IPHONE_STATUS="build failed (not attempted)"
  IPAD_STATUS="build failed (not attempted)"
fi

echo
echo "== Summary =="
echo "Mac:    $MAC_STATUS"
echo "iPhone: $IPHONE_STATUS"
echo "iPad:   $IPAD_STATUS"

if [[ "$MAC_OK" -eq 1 && "$IPHONE_OK" -eq 1 && "$IPAD_OK" -eq 1 ]]; then
  exit 0
else
  exit 1
fi
