#!/bin/bash
# Failure-injection regression tests for scripts/install-mac.sh and scripts/install-all-devices.sh.
# Uses a temporary HOME, fake bundles, and stubbed system commands.
# Performs no real builds, signing, LaunchServices, Trash, Store, or device operations.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INSTALL_MAC="$REPO_ROOT/scripts/install-mac.sh"
INSTALL_ALL="$REPO_ROOT/scripts/install-all-devices.sh"

PASS_COUNT=0
FAIL_COUNT=0
CURRENT_TEST=""

TMP_ROOT="$(mktemp -d)"
cleanup_root() {
  rm -rf "$TMP_ROOT"
}
trap cleanup_root EXIT

fail() {
  echo "FAIL [$CURRENT_TEST]: $*" >&2
  FAIL_COUNT=$((FAIL_COUNT + 1))
}

assert_eq() {
  local expected="$1" actual="$2" msg="$3"
  if [[ "$expected" != "$actual" ]]; then
    fail "$msg (expected '$expected', got '$actual')"
    return 1
  fi
  return 0
}

assert_ne() {
  local unexpected="$1" actual="$2" msg="$3"
  if [[ "$unexpected" == "$actual" ]]; then
    fail "$msg (unexpectedly equal to '$unexpected')"
    return 1
  fi
  return 0
}

assert_contains() {
  local haystack="$1" needle="$2" msg="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    fail "$msg (missing '$needle' in output)"
    return 1
  fi
  return 0
}

assert_not_contains() {
  local haystack="$1" needle="$2" msg="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    fail "$msg (unexpectedly found '$needle' in output)"
    return 1
  fi
  return 0
}

assert_file_content() {
  local path="$1" expected="$2" msg="$3"
  if [[ ! -f "$path" ]]; then
    fail "$msg (missing file $path)"
    return 1
  fi
  local actual
  actual="$(cat "$path")"
  if [[ "$actual" != "$expected" ]]; then
    fail "$msg (expected '$expected', got '$actual' in $path)"
    return 1
  fi
  return 0
}

assert_exists() {
  local path="$1" msg="$2"
  if [[ ! -e "$path" && ! -L "$path" ]]; then
    fail "$msg (expected to exist: $path)"
    return 1
  fi
  return 0
}

assert_not_exists() {
  local path="$1" msg="$2"
  if [[ -e "$path" || -L "$path" ]]; then
    fail "$msg (expected not to exist: $path)"
    return 1
  fi
  return 0
}

# Create a fake Info.plist with bundle ID and optional URL scheme
write_info_plist() {
  local path="$1" bundle_id="$2" scheme="${3:-}"
  mkdir -p "$(dirname "$path")"
  if [[ -n "$scheme" ]]; then
    cat > "$path" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key>
  <string>$bundle_id</string>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLSchemes</key>
      <array>
        <string>$scheme</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
EOF
  else
    cat > "$path" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key>
  <string>$bundle_id</string>
</dict>
</plist>
EOF
  fi
}

# Create a fake signed Mac Testing bundle with metadata files for stubbed codesign/security
create_fake_mac_bundle() {
  local app_dir="$1"
  local sentinel="$2"
  local app_id="${3:-com.loweffortapps.BookmarkCollections.Testing}"
  local share_id="${4:-com.loweffortapps.BookmarkCollections.Testing.ShareExtension}"
  local widget_id="${5:-com.loweffortapps.BookmarkCollections.Testing.TuckedWidgets}"
  local scheme="${6:-com.loweffortapps.tucked.testing}"
  local app_group="${7:-group.com.loweffortapps.BookmarkCollections.Testing}"
  local ck_env_mode="${8:-default_dev}" # default_dev | explicit_prod | profile_prod_only
  local widget_ck="${9:-no}"            # no | yes
  local team_id="${10:-2R5TZD4XAH}"
  local authority="${11:-Apple Development: Test User (ABC123)}"

  rm -rf "$app_dir"
  mkdir -p "$app_dir/Contents/PlugIns/BookmarkShareExtension.appex/Contents"
  mkdir -p "$app_dir/Contents/PlugIns/TuckedWidgetsExtension.appex/Contents"

  printf '%s' "$sentinel" > "$app_dir/Contents/SENTINEL"
  write_info_plist "$app_dir/Contents/Info.plist" "$app_id" "$scheme"
  write_info_plist "$app_dir/Contents/PlugIns/BookmarkShareExtension.appex/Contents/Info.plist" "$share_id"
  write_info_plist "$app_dir/Contents/PlugIns/TuckedWidgetsExtension.appex/Contents/Info.plist" "$widget_id"

  local comp comp_id is_ck
  for comp in \
    "$app_dir|$app_id|yes" \
    "$app_dir/Contents/PlugIns/BookmarkShareExtension.appex|$share_id|yes" \
    "$app_dir/Contents/PlugIns/TuckedWidgetsExtension.appex|$widget_id|$widget_ck"; do
    local c_path="${comp%%|*}"
    local rest="${comp#*|}"
    comp_id="${rest%%|*}"
    is_ck="${rest#*|}"

    cat > "$c_path/Contents/.fake-siginfo" <<EOF
Identifier=$comp_id
Authority=$authority
TeamIdentifier=$team_id
EOF

    local ck_xml=""
    if [[ "$is_ck" == "yes" ]]; then
      ck_xml="  <key>com.apple.developer.icloud-container-identifiers</key>
  <array><string>iCloud.com.loweffortapps.BookmarkCollections</string></array>
  <key>com.apple.developer.icloud-services</key>
  <array><string>CloudKit</string></array>"
      if [[ "$ck_env_mode" == "explicit_prod" ]]; then
        ck_xml="$ck_xml
  <key>com.apple.developer.icloud-container-environment</key>
  <string>Production</string>"
      fi
    fi

    cat > "$c_path/Contents/.fake-entitlements.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.application-identifier</key>
  <string>$team_id.$comp_id</string>
  <key>com.apple.developer.team-identifier</key>
  <string>$team_id</string>
  <key>com.apple.security.application-groups</key>
  <array><string>$app_group</string></array>
  <key>com.apple.security.get-task-allow</key>
  <true/>
$ck_xml
</dict>
</plist>
EOF

    if [[ "$is_ck" == "yes" ]]; then
      local prof_env="<array><string>Production</string><string>Development</string></array>"
      local prof_dev_containers="<array><string>iCloud.com.loweffortapps.BookmarkCollections</string></array>"
      if [[ "$ck_env_mode" == "profile_prod_only" ]]; then
        prof_env="<string>Production</string>"
        prof_dev_containers="<array/>"
      fi
      cat > "$c_path/Contents/embedded.provisionprofile" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Entitlements</key>
  <dict>
    <key>com.apple.application-identifier</key>
    <string>$team_id.$comp_id</string>
    <key>com.apple.developer.team-identifier</key>
    <string>$team_id</string>
    <key>com.apple.developer.icloud-container-environment</key>
    $prof_env
    <key>com.apple.developer.icloud-container-development-container-identifiers</key>
    $prof_dev_containers
    <key>com.apple.developer.icloud-container-identifiers</key>
    <array><string>iCloud.com.loweffortapps.BookmarkCollections</string></array>
  </dict>
</dict>
</plist>
EOF
    fi
  done
}

# Create a fake flat iOS bundle
create_fake_ios_bundle() {
  local app_dir="$1"
  local app_id="${2:-com.loweffortapps.BookmarkCollections}"
  local share_id="${3:-com.loweffortapps.BookmarkCollections.ShareExtension}"
  local widget_id="${4:-com.loweffortapps.BookmarkCollections.TuckedWidgets}"
  local scheme="${5:-com.loweffortapps.tucked}"
  local app_group="${6:-group.com.loweffortapps.BookmarkCollections}"
  local ck_env_mode="${7:-default_dev}"
  local widget_ck="${8:-no}"
  local team_id="${9:-2R5TZD4XAH}"
  local authority="${10:-Apple Development: Test User (ABC123)}"

  rm -rf "$app_dir"
  mkdir -p "$app_dir/PlugIns/BookmarkShareExtension.appex"
  mkdir -p "$app_dir/PlugIns/TuckedWidgetsExtension.appex"

  write_info_plist "$app_dir/Info.plist" "$app_id" "$scheme"
  write_info_plist "$app_dir/PlugIns/BookmarkShareExtension.appex/Info.plist" "$share_id"
  write_info_plist "$app_dir/PlugIns/TuckedWidgetsExtension.appex/Info.plist" "$widget_id"

  local comp comp_id is_ck
  for comp in \
    "$app_dir|$app_id|yes" \
    "$app_dir/PlugIns/BookmarkShareExtension.appex|$share_id|yes" \
    "$app_dir/PlugIns/TuckedWidgetsExtension.appex|$widget_id|$widget_ck"; do
    local c_path="${comp%%|*}"
    local rest="${comp#*|}"
    comp_id="${rest%%|*}"
    is_ck="${rest#*|}"

    cat > "$c_path/.fake-siginfo" <<EOF
Identifier=$comp_id
Authority=$authority
TeamIdentifier=$team_id
EOF

    local ck_xml=""
    if [[ "$is_ck" == "yes" ]]; then
      ck_xml="  <key>com.apple.developer.icloud-container-identifiers</key>
  <array><string>iCloud.com.loweffortapps.BookmarkCollections</string></array>
  <key>com.apple.developer.icloud-services</key>
  <array><string>CloudKit</string></array>"
      if [[ "$ck_env_mode" == "explicit_prod" ]]; then
        ck_xml="$ck_xml
  <key>com.apple.developer.icloud-container-environment</key>
  <string>Production</string>"
      fi
    fi

    cat > "$c_path/.fake-entitlements.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>application-identifier</key>
  <string>$team_id.$comp_id</string>
  <key>com.apple.developer.team-identifier</key>
  <string>$team_id</string>
  <key>com.apple.security.application-groups</key>
  <array><string>$app_group</string></array>
  <key>get-task-allow</key>
  <true/>
$ck_xml
</dict>
</plist>
EOF

    if [[ "$is_ck" == "yes" ]]; then
      local prof_env="<array><string>Production</string><string>Development</string></array>"
      local prof_dev_containers="<array><string>iCloud.com.loweffortapps.BookmarkCollections</string></array>"
      if [[ "$ck_env_mode" == "profile_prod_only" ]]; then
        prof_env="<string>Production</string>"
        prof_dev_containers="<array/>"
      fi
      cat > "$c_path/embedded.mobileprovision" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Entitlements</key>
  <dict>
    <key>application-identifier</key>
    <string>$team_id.$comp_id</string>
    <key>com.apple.developer.team-identifier</key>
    <string>$team_id</string>
    <key>com.apple.developer.icloud-container-environment</key>
    $prof_env
    <key>com.apple.developer.icloud-container-development-container-identifiers</key>
    $prof_dev_containers
    <key>com.apple.developer.icloud-container-identifiers</key>
    <array><string>iCloud.com.loweffortapps.BookmarkCollections</string></array>
  </dict>
</dict>
</plist>
EOF
    fi
  done
}

# Set up an isolated sandbox with default stubbed commands
setup_sandbox() {
  local name="$1"
  SB="$TMP_ROOT/$name"
  rm -rf "$SB"
  mkdir -p "$SB/home/Applications" "$SB/project/BookmarkCollections.xcodeproj" "$SB/bin" "$SB/state"
  CALL_LOG="$SB/state/calls.log"
  : > "$CALL_LOG"

  # Fake production sentinel outside user Applications (and optionally inside when testing prod ID)
  mkdir -p "$SB/fake-store/Tucked.app/Contents"
  printf 'STORE_SENTINEL_V1' > "$SB/fake-store/Tucked.app/Contents/SENTINEL"

  # Default stub: xcodebuild
  cat > "$SB/bin/xcodebuild" <<'EOF'
#!/bin/bash
echo "xcodebuild $*" >> "$SB_CALL_LOG"
if [[ "${STUB_XCODEBUILD_FAIL:-0}" -eq 1 ]]; then
  echo "simulated xcodebuild failure" >&2
  exit 1
fi
exit 0
EOF

  # Default stub: codesign
  cat > "$SB/bin/codesign" <<'EOF'
#!/bin/bash
echo "codesign $*" >> "$SB_CALL_LOG"
if [[ "$1" == "--verify" ]]; then
  if [[ "${STUB_CODESIGN_VERIFY_FAIL:-0}" -eq 1 ]]; then
    echo "simulated codesign verify failure" >&2
    exit 1
  fi
  if [[ -n "${STUB_CODESIGN_FAIL_ON_PATH:-}" && "$4" == "$STUB_CODESIGN_FAIL_ON_PATH" ]]; then
    echo "simulated codesign verify failure on $4" >&2
    exit 1
  fi
  exit 0
fi
if [[ "$1" == "-dvv" ]]; then
  target="$2"
  if [[ -f "$target/Contents/.fake-siginfo" ]]; then
    cat "$target/Contents/.fake-siginfo" >&2
  elif [[ -f "$target/.fake-siginfo" ]]; then
    cat "$target/.fake-siginfo" >&2
  else
    exit 1
  fi
  exit 0
fi
if [[ "$1" == "-d" && "$2" == "--entitlements" ]]; then
  target="$5"
  if [[ -f "$target/Contents/.fake-entitlements.plist" ]]; then
    cat "$target/Contents/.fake-entitlements.plist"
  elif [[ -f "$target/.fake-entitlements.plist" ]]; then
    cat "$target/.fake-entitlements.plist"
  else
    exit 1
  fi
  exit 0
fi
exit 1
EOF

  # Default stub: security (decodes our plain XML fake profile)
  cat > "$SB/bin/security" <<'EOF'
#!/bin/bash
echo "security $*" >> "$SB_CALL_LOG"
if [[ "$1" == "cms" && "$2" == "-D" && "$3" == "-i" ]]; then
  cat "$4"
  exit $?
fi
exit 1
EOF

  # Default stub: ditto
  cat > "$SB/bin/ditto" <<'EOF'
#!/bin/bash
echo "ditto $*" >> "$SB_CALL_LOG"
if [[ "${STUB_DITTO_FAIL:-0}" -eq 1 ]]; then
  echo "simulated ditto failure" >&2
  exit 1
fi
/usr/bin/ditto "$1" "$2"
if [[ "${STUB_DITTO_CORRUPT_STAGED:-0}" -eq 1 ]]; then
  plutil -replace CFBundleIdentifier -string "com.wrong.staged" "$2/Contents/Info.plist"
fi
EOF

  # Default stub: pgrep
  cat > "$SB/bin/pgrep" <<'EOF'
#!/bin/bash
echo "pgrep $*" >> "$SB_CALL_LOG"
if [[ "${STUB_PGREP_RUNNING:-0}" -eq 1 ]]; then
  echo "12345"
  exit 0
fi
exit 1
EOF

  # Default stub: lsregister
  cat > "$SB/bin/lsregister" <<'EOF'
#!/bin/bash
echo "lsregister $*" >> "$SB_CALL_LOG"
if [[ "$1" == "-u" && "${STUB_LSREGISTER_UNREG_FAIL:-0}" -eq 1 ]]; then
  exit 1
fi
if [[ "$1" == "-f" ]]; then
  count_file="$SB_STATE/lsreg_f_count"
  count=0
  [[ -f "$count_file" ]] && count="$(cat "$count_file")"
  count=$((count + 1))
  printf '%s' "$count" > "$count_file"
  if [[ -n "${STUB_LSREGISTER_F_FAIL_ON:-}" && "$count" -eq "$STUB_LSREGISTER_F_FAIL_ON" ]]; then
    echo "simulated lsregister -f failure #$count" >&2
    exit 1
  fi
fi
exit 0
EOF

  # Default stub: open
  cat > "$SB/bin/open" <<'EOF'
#!/bin/bash
echo "open $*" >> "$SB_CALL_LOG"
if [[ "${STUB_OPEN_FAIL:-0}" -eq 1 ]]; then
  echo "simulated open failure" >&2
  exit 1
fi
exit 0
EOF

  # Default stub: mv (supports failure/signal/race injection by call number)
  cat > "$SB/bin/mv" <<'EOF'
#!/bin/bash
count_file="$SB_STATE/mv_count"
count=0
[[ -f "$count_file" ]] && count="$(cat "$count_file")"
count=$((count + 1))
printf '%s' "$count" > "$count_file"
echo "mv#$count $*" >> "$SB_CALL_LOG"

if [[ -n "${STUB_MV_FAIL_ON:-}" && "$count" -eq "$STUB_MV_FAIL_ON" ]]; then
  echo "simulated mv failure on call #$count" >&2
  exit 1
fi

/bin/mv "$1" "$2"
rc=$?

if [[ -n "${STUB_MV_REAPPEAR_AFTER:-}" && "$count" -eq "$STUB_MV_REAPPEAR_AFTER" ]]; then
  mkdir -p "$1"
  printf 'INTRUDER' > "$1/marker"
fi

if [[ -n "${STUB_MV_SIGNAL_AFTER:-}" && "$count" -eq "$STUB_MV_SIGNAL_AFTER" ]]; then
  kill "-${STUB_MV_SIGNAL_NAME:-TERM}" "$PPID"
  sleep 1
fi

exit "$rc"
EOF

  # Default stub: xcrun (for install-all-devices.sh)
  cat > "$SB/bin/xcrun" <<'EOF'
#!/bin/bash
echo "xcrun $*" >> "$SB_CALL_LOG"
if [[ "$1" == "devicectl" && "$2" == "device" && "$3" == "install" ]]; then
  udid="$6"
  if [[ "$udid" == "00008150-00066D092EF8401C" && "${STUB_IPHONE_INSTALL_FAIL:-0}" -eq 1 ]]; then
    exit 1
  fi
  if [[ "$udid" == "00008142-001471181E47801C" && "${STUB_IPAD_INSTALL_FAIL:-0}" -eq 1 ]]; then
    exit 1
  fi
  exit 0
fi
if [[ "$1" == "devicectl" && "$2" == "device" && "$3" == "process" && "$4" == "launch" ]]; then
  udid="$6"
  if [[ "$udid" == "00008150-00066D092EF8401C" && "${STUB_IPHONE_LAUNCH_FAIL:-0}" -eq 1 ]]; then
    exit 1
  fi
  if [[ "$udid" == "00008142-001471181E47801C" && "${STUB_IPAD_LAUNCH_FAIL:-0}" -eq 1 ]]; then
    exit 1
  fi
  exit 0
fi
exit 1
EOF

  # Default stub: install-mac helper for install-all-devices.sh
  cat > "$SB/bin/install-mac-stub" <<'EOF'
#!/bin/bash
echo "install-mac $*" >> "$SB_CALL_LOG"
if [[ "${STUB_MAC_HELPER_FAIL:-0}" -eq 1 ]]; then
  exit 1
fi
exit 0
EOF

  chmod +x "$SB/bin/"*
}

run_mac_installer() {
  local out_file="$SB/state/out.log"
  HOME="$SB/home" \
  SB_CALL_LOG="$CALL_LOG" \
  SB_STATE="$SB/state" \
  TUCKED_TEST_PROJECT_DIR="$SB/project" \
  TUCKED_TEST_XCODEBUILD="$SB/bin/xcodebuild" \
  TUCKED_TEST_CODESIGN="$SB/bin/codesign" \
  TUCKED_TEST_SECURITY="$SB/bin/security" \
  TUCKED_TEST_DITTO="$SB/bin/ditto" \
  TUCKED_TEST_PGREP="$SB/bin/pgrep" \
  TUCKED_TEST_LSREGISTER="$SB/bin/lsregister" \
  TUCKED_TEST_OPEN="$SB/bin/open" \
  TUCKED_TEST_MV="$SB/bin/mv" \
  /bin/bash "$INSTALL_MAC" > "$out_file" 2>&1
  LAST_RC=$?
  LAST_OUT="$(cat "$out_file")"
}

run_all_installer() {
  local stdin_mode="$1" # eof | text:<str> | flag
  shift
  local out_file="$SB/state/out.log"
  if [[ "$stdin_mode" == "eof" ]]; then
    HOME="$SB/home" \
    SB_CALL_LOG="$CALL_LOG" \
    SB_STATE="$SB/state" \
    TUCKED_TEST_PROJECT_DIR="$SB/project" \
    TUCKED_TEST_INSTALL_MAC="$SB/bin/install-mac-stub" \
    TUCKED_TEST_XCODEBUILD="$SB/bin/xcodebuild" \
    TUCKED_TEST_XCRUN="$SB/bin/xcrun" \
    TUCKED_TEST_CODESIGN="$SB/bin/codesign" \
    TUCKED_TEST_SECURITY="$SB/bin/security" \
    /bin/bash "$INSTALL_ALL" "$@" </dev/null > "$out_file" 2>&1
  elif [[ "$stdin_mode" == text:* ]]; then
    local input="${stdin_mode#text:}"
    printf '%s\n' "$input" | \
    HOME="$SB/home" \
    SB_CALL_LOG="$CALL_LOG" \
    SB_STATE="$SB/state" \
    TUCKED_TEST_PROJECT_DIR="$SB/project" \
    TUCKED_TEST_INSTALL_MAC="$SB/bin/install-mac-stub" \
    TUCKED_TEST_XCODEBUILD="$SB/bin/xcodebuild" \
    TUCKED_TEST_XCRUN="$SB/bin/xcrun" \
    TUCKED_TEST_CODESIGN="$SB/bin/codesign" \
    TUCKED_TEST_SECURITY="$SB/bin/security" \
    /bin/bash "$INSTALL_ALL" "$@" > "$out_file" 2>&1
  else
    HOME="$SB/home" \
    SB_CALL_LOG="$CALL_LOG" \
    SB_STATE="$SB/state" \
    TUCKED_TEST_PROJECT_DIR="$SB/project" \
    TUCKED_TEST_INSTALL_MAC="$SB/bin/install-mac-stub" \
    TUCKED_TEST_XCODEBUILD="$SB/bin/xcodebuild" \
    TUCKED_TEST_XCRUN="$SB/bin/xcrun" \
    TUCKED_TEST_CODESIGN="$SB/bin/codesign" \
    TUCKED_TEST_SECURITY="$SB/bin/security" \
    /bin/bash "$INSTALL_ALL" "$@" </dev/null > "$out_file" 2>&1
  fi
  LAST_RC=$?
  LAST_OUT="$(cat "$out_file")"
}

run_test() {
  CURRENT_TEST="$1"
  local before_fails="$FAIL_COUNT"
  "$1"
  if [[ "$FAIL_COUNT" -eq "$before_fails" ]]; then
    PASS_COUNT=$((PASS_COUNT + 1))
    echo "PASS: $CURRENT_TEST"
  fi
}

# ============================================================================
# Row 1: Pre-flight guards (Non-Debug, unexpected destination, running, symlinked parent)
# ============================================================================

test_mac_non_debug_rejected() {
  setup_sandbox "mac_non_debug"
  CONFIGURATION=Release run_mac_installer
  assert_ne 0 "$LAST_RC" "Non-Debug must exit nonzero"
  assert_eq "" "$(cat "$CALL_LOG")" "No commands should run for Non-Debug"
  assert_file_content "$SB/fake-store/Tucked.app/Contents/SENTINEL" "STORE_SENTINEL_V1" "Store sentinel untouched"
}

test_mac_unexpected_destination_prod_id() {
  setup_sandbox "mac_dest_prod"
  local dest="$SB/home/Applications/Tucked Testing.app"
  mkdir -p "$dest/Contents"
  write_info_plist "$dest/Contents/Info.plist" "com.loweffortapps.BookmarkCollections" "com.loweffortapps.tucked"
  printf 'PROD_SENTINEL' > "$dest/Contents/SENTINEL"
  run_mac_installer
  assert_ne 0 "$LAST_RC" "Production bundle ID at destination must fail"
  assert_file_content "$dest/Contents/SENTINEL" "PROD_SENTINEL" "Production bundle sentinel untouched"
  assert_not_contains "$(cat "$CALL_LOG")" "mv#" "No mv should run"
  assert_not_contains "$(cat "$CALL_LOG")" "lsregister" "No lsregister should run"
  assert_not_contains "$(cat "$CALL_LOG")" "open " "No open should run"
}

test_mac_unexpected_destination_ordinary_dir() {
  setup_sandbox "mac_dest_dir"
  local dest="$SB/home/Applications/Tucked Testing.app"
  mkdir -p "$dest"
  printf 'ORDINARY' > "$dest/file.txt"
  run_mac_installer
  assert_ne 0 "$LAST_RC" "Ordinary directory destination must fail"
  assert_file_content "$dest/file.txt" "ORDINARY" "Ordinary directory untouched"
  assert_not_contains "$(cat "$CALL_LOG")" "mv#" "No mv should run"
}

test_mac_unexpected_destination_symlinks() {
  setup_sandbox "mac_dest_symlink"
  local dest="$SB/home/Applications/Tucked Testing.app"
  ln -s "$SB/fake-store/Tucked.app" "$dest"
  run_mac_installer
  assert_ne 0 "$LAST_RC" "Symlink destination must fail"
  assert_file_content "$SB/fake-store/Tucked.app/Contents/SENTINEL" "STORE_SENTINEL_V1" "Symlink target untouched"

  rm -f "$dest"
  ln -s "$SB/does-not-exist" "$dest"
  run_mac_installer
  assert_ne 0 "$LAST_RC" "Dangling symlink destination must fail"
  assert_not_contains "$(cat "$CALL_LOG")" "mv#" "No mv on dangling symlink"
}

test_mac_running_app_rejected() {
  setup_sandbox "mac_running"
  STUB_PGREP_RUNNING=1 run_mac_installer
  assert_ne 0 "$LAST_RC" "Running test app must fail"
  assert_not_contains "$(cat "$CALL_LOG")" "xcodebuild" "Should fail before build"
  assert_not_contains "$(cat "$CALL_LOG")" "mv#" "No mv when running"
}

test_mac_symlinked_parent_rejected() {
  setup_sandbox "mac_sym_parent"
  rmdir "$SB/home/Applications"
  ln -s "$SB/fake-store" "$SB/home/Applications"
  run_mac_installer
  assert_ne 0 "$LAST_RC" "Symlinked Applications parent must fail"
  assert_file_content "$SB/fake-store/Tucked.app/Contents/SENTINEL" "STORE_SENTINEL_V1" "Target untouched"
  assert_not_contains "$(cat "$CALL_LOG")" "mv#" "No mv on symlinked Applications"
}

# ============================================================================
# Row 2: Build, ID, signature, entitlement, ditto, and staged verification failures
# ============================================================================

test_mac_build_and_artifact_failures() {
  local cases="build_fail wrong_share_id prod_group explicit_prod_ck profile_prod_ck widget_ck codesign_fail ditto_fail staged_corrupt"
  local c
  for c in $cases; do
    setup_sandbox "mac_art_$c"
    local installed="$SB/home/Applications/Tucked Testing.app"
    local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
    create_fake_mac_bundle "$installed" "OLD_V1"

    case "$c" in
      build_fail)
        STUB_XCODEBUILD_FAIL=1 run_mac_installer
        ;;
      wrong_share_id)
        create_fake_mac_bundle "$built" "NEW_V2" \
          "com.loweffortapps.BookmarkCollections.Testing" \
          "com.loweffortapps.BookmarkCollections.ShareExtension"
        run_mac_installer
        ;;
      prod_group)
        create_fake_mac_bundle "$built" "NEW_V2" \
          "com.loweffortapps.BookmarkCollections.Testing" \
          "com.loweffortapps.BookmarkCollections.Testing.ShareExtension" \
          "com.loweffortapps.BookmarkCollections.Testing.TuckedWidgets" \
          "com.loweffortapps.tucked.testing" \
          "group.com.loweffortapps.BookmarkCollections"
        run_mac_installer
        ;;
      explicit_prod_ck)
        create_fake_mac_bundle "$built" "NEW_V2" \
          "com.loweffortapps.BookmarkCollections.Testing" \
          "com.loweffortapps.BookmarkCollections.Testing.ShareExtension" \
          "com.loweffortapps.BookmarkCollections.Testing.TuckedWidgets" \
          "com.loweffortapps.tucked.testing" \
          "group.com.loweffortapps.BookmarkCollections.Testing" \
          "explicit_prod"
        run_mac_installer
        ;;
      profile_prod_ck)
        create_fake_mac_bundle "$built" "NEW_V2" \
          "com.loweffortapps.BookmarkCollections.Testing" \
          "com.loweffortapps.BookmarkCollections.Testing.ShareExtension" \
          "com.loweffortapps.BookmarkCollections.Testing.TuckedWidgets" \
          "com.loweffortapps.tucked.testing" \
          "group.com.loweffortapps.BookmarkCollections.Testing" \
          "profile_prod_only"
        run_mac_installer
        ;;
      widget_ck)
        create_fake_mac_bundle "$built" "NEW_V2" \
          "com.loweffortapps.BookmarkCollections.Testing" \
          "com.loweffortapps.BookmarkCollections.Testing.ShareExtension" \
          "com.loweffortapps.BookmarkCollections.Testing.TuckedWidgets" \
          "com.loweffortapps.tucked.testing" \
          "group.com.loweffortapps.BookmarkCollections.Testing" \
          "default_dev" "yes"
        run_mac_installer
        ;;
      codesign_fail)
        create_fake_mac_bundle "$built" "NEW_V2"
        STUB_CODESIGN_VERIFY_FAIL=1 run_mac_installer
        ;;
      ditto_fail)
        create_fake_mac_bundle "$built" "NEW_V2"
        STUB_DITTO_FAIL=1 run_mac_installer
        ;;
      staged_corrupt)
        create_fake_mac_bundle "$built" "NEW_V2"
        STUB_DITTO_CORRUPT_STAGED=1 run_mac_installer
        ;;
    esac

    assert_ne 0 "$LAST_RC" "Case $c must exit nonzero"
    assert_file_content "$installed/Contents/SENTINEL" "OLD_V1" "Case $c: old bundle must stay unchanged"
    assert_not_contains "$(cat "$CALL_LOG")" "mv#" "Case $c: no mv before validation passes"
    assert_not_contains "$(cat "$CALL_LOG")" "lsregister" "Case $c: no lsregister"
    assert_not_contains "$(cat "$CALL_LOG")" "open " "Case $c: no open"
  done
}

# ============================================================================
# Row 3: Preserve failure, destination reappears before placement, concurrent run
# ============================================================================

test_mac_preserve_failure() {
  setup_sandbox "mac_preserve_fail"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_MV_FAIL_ON=1 run_mac_installer
  assert_ne 0 "$LAST_RC" "Preserve failure must exit nonzero"
  assert_file_content "$installed/Contents/SENTINEL" "OLD_V1" "Old bundle stays in place"
  assert_not_contains "$(cat "$CALL_LOG")" "lsregister" "No lsregister on preserve failure"
}

test_mac_destination_reappears_before_placement() {
  setup_sandbox "mac_dest_reappear"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_MV_REAPPEAR_AFTER=1 run_mac_installer
  assert_ne 0 "$LAST_RC" "Reappeared destination must abort placement"
  assert_file_content "$installed/marker" "INTRUDER" "Must not overwrite or nest into intruder"
  assert_not_exists "$installed/Tucked Testing.app" "Must not nest staged app inside destination"
  assert_contains "$LAST_OUT" "Previous Tucked Testing bundle preserved at:" "Must print recovery path"
  local rec
  rec="$(find "$SB/home/Applications" -path "*/previous/Tucked Testing.app/Contents/SENTINEL" | head -n 1)"
  assert_file_content "$rec" "OLD_V1" "Old bundle preserved in recovery path"
}

test_mac_concurrent_run_rejected() {
  setup_sandbox "mac_concurrent"
  mkdir -p "$SB/home/Applications/.tucked-testing-install.lock.noindex"
  printf '99999\n' > "$SB/home/Applications/.tucked-testing-install.lock.noindex/pid"
  local installed="$SB/home/Applications/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"

  run_mac_installer
  assert_ne 0 "$LAST_RC" "Concurrent run must fail"
  assert_contains "$LAST_OUT" "already running" "Must report lock contention"
  assert_file_content "$installed/Contents/SENTINEL" "OLD_V1" "Old bundle untouched"
  assert_exists "$SB/home/Applications/.tucked-testing-install.lock.noindex" "Must not delete other run's lock"
}

# ============================================================================
# Row 4: Fail new placement, fail final verify, fail registration + first-install variant
# ============================================================================

test_mac_fail_new_placement_restores_old() {
  setup_sandbox "mac_fail_place"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_MV_FAIL_ON=2 run_mac_installer
  assert_ne 0 "$LAST_RC" "Placement failure must exit nonzero"
  assert_file_content "$installed/Contents/SENTINEL" "OLD_V1" "Old bundle restored to exact path"
  assert_contains "$(cat "$CALL_LOG")" "lsregister -f $installed" "Restored bundle re-registered"
  assert_not_contains "$(cat "$CALL_LOG")" "open " "No launch after rollback"
}

test_mac_fail_final_verify_restores_old() {
  setup_sandbox "mac_fail_final_verify"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_CODESIGN_FAIL_ON_PATH="$installed" run_mac_installer
  assert_ne 0 "$LAST_RC" "Final verify failure must exit nonzero"
  assert_file_content "$installed/Contents/SENTINEL" "OLD_V1" "Old bundle restored after final verify failure"
  assert_contains "$(cat "$CALL_LOG")" "lsregister -f $installed" "Restored bundle re-registered"
  assert_not_contains "$(cat "$CALL_LOG")" "open " "No launch after final verify failure"
}

test_mac_fail_registration_restores_old() {
  setup_sandbox "mac_fail_reg"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_LSREGISTER_F_FAIL_ON=1 run_mac_installer
  assert_ne 0 "$LAST_RC" "Registration failure must exit nonzero"
  assert_file_content "$installed/Contents/SENTINEL" "OLD_V1" "Old bundle restored after registration failure"
  local f_count
  f_count="$(cat "$SB/state/lsreg_f_count")"
  assert_eq "2" "$f_count" "lsregister -f called for new bundle then for restored old bundle"
  assert_not_contains "$(cat "$CALL_LOG")" "open " "No launch after registration failure"
}

test_mac_first_install_failure_quarantines_bad_new() {
  setup_sandbox "mac_first_install_fail"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_LSREGISTER_F_FAIL_ON=1 run_mac_installer
  assert_ne 0 "$LAST_RC" "First install failure must exit nonzero"
  assert_not_exists "$installed" "Bad new bundle must not remain at install path"
  local quar
  quar="$(find "$SB/home/Applications" -path "*/failed-new/Tucked Testing.app/Contents/SENTINEL" | head -n 1)"
  assert_file_content "$quar" "NEW_V2" "Bad new bundle quarantined"
  assert_contains "$LAST_OUT" "no previous Tucked Testing bundle to restore" "Reports first-install failure"
}

# ============================================================================
# Row 5: Rollback failure, INT/TERM between swap phases, abandoned transaction
# ============================================================================

test_mac_rollback_failure_preserves_recovery() {
  setup_sandbox "mac_rollback_fail"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  # mv#1 preserve old, mv#2 place new, lsregister -f #1 fails -> rollback mv#3 quarantine new, mv#4 restore old FAILS
  STUB_LSREGISTER_F_FAIL_ON=1 STUB_MV_FAIL_ON=4 run_mac_installer
  assert_ne 0 "$LAST_RC" "Rollback failure must exit nonzero"
  assert_contains "$LAST_OUT" "Previous Tucked Testing bundle preserved at:" "Prints exact recovery path"
  local rec
  rec="$(find "$SB/home/Applications" -path "*/previous/Tucked Testing.app/Contents/SENTINEL" | head -n 1)"
  assert_file_content "$rec" "OLD_V1" "Old bundle preserved when rollback fails"
}

test_mac_signal_between_swap_phases_preserves_recovery() {
  setup_sandbox "mac_sigterm"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_MV_SIGNAL_AFTER=1 STUB_MV_SIGNAL_NAME=TERM run_mac_installer
  assert_ne 0 "$LAST_RC" "SIGTERM during swap must exit nonzero"
  assert_contains "$LAST_OUT" "Previous Tucked Testing bundle preserved at:" "Prints exact recovery path on SIGTERM"
  local rec
  rec="$(find "$SB/home/Applications" -path "*/previous/Tucked Testing.app/Contents/SENTINEL" | head -n 1)"
  assert_file_content "$rec" "OLD_V1" "Old bundle preserved on SIGTERM"
}

test_mac_abandoned_transaction_blocks_retry() {
  setup_sandbox "mac_abandoned"
  local stale_tx="$SB/home/Applications/.tucked-testing-tx.noindex.stale123"
  create_fake_mac_bundle "$stale_tx/previous/Tucked Testing.app" "STALE_OLD_V1"

  run_mac_installer
  assert_ne 0 "$LAST_RC" "Abandoned transaction must stop new run"
  assert_contains "$LAST_OUT" "$stale_tx" "Reports exact abandoned transaction path"
  assert_contains "$LAST_OUT" "$stale_tx/previous/Tucked Testing.app" "Reports exact recovery bundle path"
  assert_file_content "$stale_tx/previous/Tucked Testing.app/Contents/SENTINEL" "STALE_OLD_V1" "Never auto-deletes unresolved backup"
}

# ============================================================================
# Row 6: Successful Mac update + launch failure
# ============================================================================

test_mac_success_update() {
  setup_sandbox "mac_success"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  run_mac_installer
  assert_eq 0 "$LAST_RC" "Successful update must exit 0"
  assert_file_content "$installed/Contents/SENTINEL" "NEW_V2" "New bundle installed"
  assert_contains "$LAST_OUT" "Installed and launched" "Reports installed and launched"
  local leftover
  leftover="$(find "$SB/home/Applications" -maxdepth 1 -name ".tucked-testing-tx.noindex.*" | head -n 1)"
  assert_eq "" "$leftover" "Transaction directory cleaned after full success"
  assert_not_exists "$SB/home/Applications/.tucked-testing-install.lock.noindex" "Lock released"
  assert_file_content "$SB/fake-store/Tucked.app/Contents/SENTINEL" "STORE_SENTINEL_V1" "Store sentinel untouched"

  # Assert call order: xcodebuild -> ditto -> mv#1 (preserve) -> mv#2 (place) -> lsregister -u -> lsregister -f -> open
  local l_build l_ditto l_mv1 l_mv2 l_lsu l_lsf l_open
  l_build="$(grep -n '^xcodebuild ' "$CALL_LOG" | head -n 1 | cut -d: -f1)"
  l_ditto="$(grep -n '^ditto ' "$CALL_LOG" | head -n 1 | cut -d: -f1)"
  l_mv1="$(grep -n '^mv#1 ' "$CALL_LOG" | head -n 1 | cut -d: -f1)"
  l_mv2="$(grep -n '^mv#2 ' "$CALL_LOG" | head -n 1 | cut -d: -f1)"
  l_lsu="$(grep -n '^lsregister -u ' "$CALL_LOG" | head -n 1 | cut -d: -f1)"
  l_lsf="$(grep -n '^lsregister -f ' "$CALL_LOG" | head -n 1 | cut -d: -f1)"
  l_open="$(grep -n '^open ' "$CALL_LOG" | head -n 1 | cut -d: -f1)"
  if ! [[ "$l_build" -lt "$l_ditto" && "$l_ditto" -lt "$l_mv1" && "$l_mv1" -lt "$l_mv2" && "$l_mv2" -lt "$l_lsu" && "$l_lsu" -lt "$l_lsf" && "$l_lsf" -lt "$l_open" ]]; then
    fail "Unexpected call order (build=$l_build ditto=$l_ditto mv1=$l_mv1 mv2=$l_mv2 lsu=$l_lsu lsf=$l_lsf open=$l_open)"
  fi
}

test_mac_launch_failure_keeps_recovery() {
  setup_sandbox "mac_launch_fail"
  local installed="$SB/home/Applications/Tucked Testing.app"
  local built="$SB/project/build/Testing.noindex/Build/Products/Debug/Tucked Testing.app"
  create_fake_mac_bundle "$installed" "OLD_V1"
  create_fake_mac_bundle "$built" "NEW_V2"

  STUB_OPEN_FAIL=1 run_mac_installer
  assert_ne 0 "$LAST_RC" "Launch failure must exit nonzero"
  assert_file_content "$installed/Contents/SENTINEL" "NEW_V2" "New bundle remains installed (no swap under possible launch)"
  assert_contains "$LAST_OUT" "launch request failed" "Reports installed but launch failed"
  local rec
  rec="$(find "$SB/home/Applications" -path "*/previous/Tucked Testing.app/Contents/SENTINEL" | head -n 1)"
  assert_file_content "$rec" "OLD_V1" "Prior recovery copy retained on launch failure"
}

# ============================================================================
# Row 7: install-all-devices.sh EOF/decline, iOS build/validation failure, Mac helper failure
# ============================================================================

test_all_eof_and_decline_fail_closed() {
  setup_sandbox "all_eof"
  run_all_installer "eof"
  assert_ne 0 "$LAST_RC" "EOF on confirmation must fail closed"
  assert_eq "" "$(cat "$CALL_LOG")" "No actions on EOF"

  setup_sandbox "all_empty"
  run_all_installer "text:"
  assert_ne 0 "$LAST_RC" "Empty Enter must fail closed"
  assert_eq "" "$(cat "$CALL_LOG")" "No actions on empty Enter"

  setup_sandbox "all_no"
  run_all_installer "text:no"
  assert_ne 0 "$LAST_RC" "Decline must fail closed"
  assert_eq "" "$(cat "$CALL_LOG")" "No actions on decline"
}

test_all_ios_build_and_validation_failures() {
  setup_sandbox "all_ios_build_fail"
  STUB_XCODEBUILD_FAIL=1 run_all_installer "flag" --confirm-ios-replace
  assert_ne 0 "$LAST_RC" "iOS build failure must exit nonzero"
  assert_not_contains "$(cat "$CALL_LOG")" "devicectl" "No devicectl calls on iOS build failure"
  assert_contains "$LAST_OUT" "iPhone: build failed (not attempted)" "Summary reports iPhone build failed"
  assert_contains "$LAST_OUT" "iPad:   build failed (not attempted)" "Summary reports iPad build failed"

  local vcase
  for vcase in bad_ext_id bad_group prod_ck widget_ck; do
    setup_sandbox "all_ios_val_$vcase"
    local ios_app="$SB/project/build/DerivedData.noindex/Build/Products/Debug-iphoneos/Tucked.app"
    case "$vcase" in
      bad_ext_id)
        create_fake_ios_bundle "$ios_app" \
          "com.loweffortapps.BookmarkCollections" \
          "com.loweffortapps.BookmarkCollections.WrongShare"
        ;;
      bad_group)
        create_fake_ios_bundle "$ios_app" \
          "com.loweffortapps.BookmarkCollections" \
          "com.loweffortapps.BookmarkCollections.ShareExtension" \
          "com.loweffortapps.BookmarkCollections.TuckedWidgets" \
          "com.loweffortapps.tucked" \
          "group.com.loweffortapps.BookmarkCollections.Testing"
        ;;
      prod_ck)
        create_fake_ios_bundle "$ios_app" \
          "com.loweffortapps.BookmarkCollections" \
          "com.loweffortapps.BookmarkCollections.ShareExtension" \
          "com.loweffortapps.BookmarkCollections.TuckedWidgets" \
          "com.loweffortapps.tucked" \
          "group.com.loweffortapps.BookmarkCollections" \
          "explicit_prod"
        ;;
      widget_ck)
        create_fake_ios_bundle "$ios_app" \
          "com.loweffortapps.BookmarkCollections" \
          "com.loweffortapps.BookmarkCollections.ShareExtension" \
          "com.loweffortapps.BookmarkCollections.TuckedWidgets" \
          "com.loweffortapps.tucked" \
          "group.com.loweffortapps.BookmarkCollections" \
          "default_dev" "yes"
        ;;
    esac
    run_all_installer "flag" --confirm-ios-replace
    assert_ne 0 "$LAST_RC" "iOS validation $vcase must exit nonzero"
    assert_not_contains "$(cat "$CALL_LOG")" "devicectl" "iOS validation $vcase must not call devicectl"
    assert_contains "$LAST_OUT" "validation failed (not attempted)" "Summary reports validation failed"
  done
}

test_all_mac_failure_continues_ios_and_exits_nonzero() {
  setup_sandbox "all_mac_fail"
  create_fake_ios_bundle "$SB/project/build/DerivedData.noindex/Build/Products/Debug-iphoneos/Tucked.app"
  STUB_MAC_HELPER_FAIL=1 run_all_installer "flag" --confirm-ios-replace
  assert_ne 0 "$LAST_RC" "Mac failure must cause aggregate nonzero exit"
  assert_contains "$LAST_OUT" "Mac:    failed" "Summary reports Mac failed"
  assert_contains "$LAST_OUT" "iPhone: installed and launched" "iPhone still attempted and succeeded"
  assert_contains "$LAST_OUT" "iPad:   installed and launched" "iPad still attempted and succeeded"
}

# ============================================================================
# Row 8: Per-device install/launch failure matrix and all-succeed
# ============================================================================

test_all_device_failure_matrix() {
  # 1. iPhone install fails, iPad succeeds
  setup_sandbox "all_iphone_inst_fail"
  create_fake_ios_bundle "$SB/project/build/DerivedData.noindex/Build/Products/Debug-iphoneos/Tucked.app"
  STUB_IPHONE_INSTALL_FAIL=1 run_all_installer "flag" --confirm-ios-replace
  assert_ne 0 "$LAST_RC" "iPhone install fail must exit nonzero"
  assert_not_contains "$(cat "$CALL_LOG")" "process launch --device 00008150-00066D092EF8401C" "Never launch iPhone after failed install"
  assert_contains "$LAST_OUT" "iPhone: install failed" "iPhone status install failed"
  assert_contains "$LAST_OUT" "iPad:   installed and launched" "iPad still succeeded"

  # 2. iPad launch fails, iPhone succeeds
  setup_sandbox "all_ipad_launch_fail"
  create_fake_ios_bundle "$SB/project/build/DerivedData.noindex/Build/Products/Debug-iphoneos/Tucked.app"
  STUB_IPAD_LAUNCH_FAIL=1 run_all_installer "flag" --confirm-ios-replace
  assert_ne 0 "$LAST_RC" "iPad launch fail must exit nonzero"
  assert_contains "$LAST_OUT" "iPhone: installed and launched" "iPhone succeeded"
  assert_contains "$LAST_OUT" "iPad:   installed, launch failed" "iPad shows installed, launch failed"

  # 3. Inverse: iPhone launch fails, iPad install fails
  setup_sandbox "all_inverse_fails"
  create_fake_ios_bundle "$SB/project/build/DerivedData.noindex/Build/Products/Debug-iphoneos/Tucked.app"
  STUB_IPHONE_LAUNCH_FAIL=1 STUB_IPAD_INSTALL_FAIL=1 run_all_installer "flag" --confirm-ios-replace
  assert_ne 0 "$LAST_RC" "Inverse failures must exit nonzero"
  assert_contains "$LAST_OUT" "iPhone: installed, launch failed" "iPhone shows installed, launch failed"
  assert_contains "$LAST_OUT" "iPad:   install failed" "iPad shows install failed"
  assert_not_contains "$(cat "$CALL_LOG")" "process launch --device 00008142-001471181E47801C" "Never launch iPad after failed install"

  # 4. Both iOS devices fail
  setup_sandbox "all_both_fail"
  create_fake_ios_bundle "$SB/project/build/DerivedData.noindex/Build/Products/Debug-iphoneos/Tucked.app"
  STUB_IPHONE_INSTALL_FAIL=1 STUB_IPAD_INSTALL_FAIL=1 run_all_installer "flag" --confirm-ios-replace
  assert_ne 0 "$LAST_RC" "Both devices failing must exit nonzero"
  assert_contains "$LAST_OUT" "iPhone: install failed" "iPhone install failed"
  assert_contains "$LAST_OUT" "iPad:   install failed" "iPad install failed"
  assert_not_contains "$(cat "$CALL_LOG")" "process launch" "Never launch either device after failed install"

  # 5. All succeed with interactive 'yes'
  setup_sandbox "all_succeed_yes"
  create_fake_ios_bundle "$SB/project/build/DerivedData.noindex/Build/Products/Debug-iphoneos/Tucked.app"
  run_all_installer "text:yes"
  assert_eq 0 "$LAST_RC" "All succeed with 'yes' must exit 0"
  assert_contains "$LAST_OUT" "Mac:    installed and launched" "Mac ok"
  assert_contains "$LAST_OUT" "iPhone: installed and launched" "iPhone ok"
  assert_contains "$LAST_OUT" "iPad:   installed and launched" "iPad ok"
}

run_test test_mac_non_debug_rejected
run_test test_mac_unexpected_destination_prod_id
run_test test_mac_unexpected_destination_ordinary_dir
run_test test_mac_unexpected_destination_symlinks
run_test test_mac_running_app_rejected
run_test test_mac_symlinked_parent_rejected
run_test test_mac_build_and_artifact_failures
run_test test_mac_preserve_failure
run_test test_mac_destination_reappears_before_placement
run_test test_mac_concurrent_run_rejected
run_test test_mac_fail_new_placement_restores_old
run_test test_mac_fail_final_verify_restores_old
run_test test_mac_fail_registration_restores_old
run_test test_mac_first_install_failure_quarantines_bad_new
run_test test_mac_rollback_failure_preserves_recovery
run_test test_mac_signal_between_swap_phases_preserves_recovery
run_test test_mac_abandoned_transaction_blocks_retry
run_test test_mac_success_update
run_test test_mac_launch_failure_keeps_recovery
run_test test_all_eof_and_decline_fail_closed
run_test test_all_ios_build_and_validation_failures
run_test test_all_mac_failure_continues_ios_and_exits_nonzero
run_test test_all_device_failure_matrix

echo
echo "Installer regression suite: $PASS_COUNT passed, $FAIL_COUNT failed."
[[ "$FAIL_COUNT" -eq 0 ]]
