#!/usr/bin/env bash
# Tests the app against the Firebase emulators, see "Running the emulator tests" in CONTRIBUTING.md.
set -euo pipefail
# The Firebase CLI handles Ctrl+C itself and can exit with 0; without the trap, the next part would start.
trap 'exit 130' INT
cd "$(dirname "${BASH_SOURCE[0]}")/.."

readonly chrome_version=159.0.8154.112
readonly chrome_dir=.chrome-for-testing/$chrome_version
readonly chromedriver_port=4444
readonly avd=api36
readonly avd_port=5580
readonly boot_timeout_seconds=300
readonly smoke_test_target=--target=integration_test/smoke_test.dart
readonly smoke_test_driver=--driver=test_driver/integration_test.dart
readonly local_backend=--dart-define-from-file=config/local.json

main() {
  case "${1:-all}" in
    all)
      require_free_emulator_ports
      test_rules
      test_web
      test_android
      ;;
    rules | web | android)
      require_free_emulator_ports
      "test_$1"
      ;;
    *)
      echo "Usage: tool/emulator_tests.sh [rules|web|android]" >&2
      exit 2
      ;;
  esac
}

require_free_emulator_ports() {
  local port
  for port in $(node -p "Object.values(require('./firebase.json').emulators).flatMap((e) => e.port ?? []).join(' ')"); do
    if (exec 3<>"/dev/tcp/localhost/$port") 2>/dev/null; then
      echo "Port $port is in use. Local Firebase emulators may be running; stop them first." >&2
      exit 1
    fi
  done
}

test_rules() {
  install_rules_test_packages
  with_firebase_emulators firestore "npm --prefix rules_test test"
}

# The bodies of test_web and test_android are subshells, so each EXIT trap cleans up after its own part.
test_web() (
  download_chrome
  "$chrome_dir/chromedriver-linux64/chromedriver" --port="$chromedriver_port" >build/chromedriver.log 2>&1 &
  trap "kill $!" EXIT
  with_firebase_emulators auth,firestore "flutter drive $smoke_test_driver $smoke_test_target \
    $local_backend -d web-server --browser-name=chrome --headless --driver-port=$chromedriver_port \
    --chrome-binary=$chrome_dir/chrome-headless-shell-linux64/chrome-headless-shell"
)

test_android() (
  android_sdk=$(find_android_sdk)
  # Built before start_avd, because both in parallel overload the developer machine.
  flutter_for_android build apk --debug "$smoke_test_target" "$local_backend"
  adb start-server >/dev/null
  serial=$(running_avd_serial)
  if [[ -z $serial ]]; then
    serial=emulator-$avd_port
    trap 'adb -s "$serial" emu kill; wait' EXIT
    start_avd
  fi
  wait_for_boot "$serial"
  with_firebase_emulators auth,firestore "$(flutter_command_for_android drive "$smoke_test_driver" "$smoke_test_target" \
    --use-application-binary=build/app/outputs/flutter-apk/app-debug.apk -d "$serial")"
)

# Each call starts new emulators, so every part begins with empty data.
with_firebase_emulators() {
  firebase emulators:exec --project default --only "$1" "$2"
}

install_rules_test_packages() {
  if [[ rules_test/package-lock.json -nt rules_test/node_modules/.package-lock.json ]]; then
    npm --prefix rules_test ci
  fi
}

download_chrome() {
  mkdir -p build "$chrome_dir"
  local binary
  for binary in chrome-headless-shell chromedriver; do
    if [[ ! -d $chrome_dir/$binary-linux64 ]]; then
      curl -fsS -o "$chrome_dir/$binary.zip" \
        "https://storage.googleapis.com/chrome-for-testing-public/$chrome_version/linux64/$binary-linux64.zip"
      unzip -qo "$chrome_dir/$binary.zip" -d "$chrome_dir/$binary.partial"
      mv "$chrome_dir/$binary.partial/$binary-linux64" "$chrome_dir/"
      rm -r "$chrome_dir/$binary.zip" "$chrome_dir/$binary.partial"
    fi
  done
}

flutter_for_android() {
  bash -c "$(flutter_command_for_android "$@")"
}

flutter_command_for_android() {
  if is_wsl; then
    # PowerShell leaves $LASTEXITCODE unset if it does not find flutter, and would then exit with 0.
    echo "powershell.exe -NoProfile -Command '\$LASTEXITCODE = 1; flutter $*; exit \$LASTEXITCODE' </dev/null"
  else
    echo "flutter $*"
  fi
}

running_avd_serial() {
  local serial
  for serial in $(adb devices | grep -o '^emulator-[0-9]*'); do
    if [[ $(adb -s "$serial" emu avd name | head -n 1) == "$avd" ]]; then
      echo "$serial"
    fi
  done
}

start_avd() {
  "$(sdk_binary emulator/emulator)" -avd "$avd" -port "$avd_port" \
    -no-window -no-audio -no-snapshot-save >build/android-emulator.log 2>&1 </dev/null &
}

wait_for_boot() {
  local deadline=$((SECONDS + boot_timeout_seconds))
  until [[ $(adb -s "$1" shell getprop sys.boot_completed 2>/dev/null) == 1 ]]; do
    if ((SECONDS > deadline)); then
      echo "$avd did not boot within $boot_timeout_seconds seconds, see build/android-emulator.log." >&2
      exit 1
    fi
    sleep 2
  done
}

# adb.exe ends lines with CR LF.
adb() {
  "$(sdk_binary platform-tools/adb)" "$@" </dev/null | tr -d '\r'
}

sdk_binary() {
  if is_wsl; then
    echo "$android_sdk/$1.exe"
  else
    echo "$android_sdk/$1"
  fi
}

find_android_sdk() {
  if is_wsl; then
    wslpath "$(powershell.exe -NoProfile -Command '$env:LOCALAPPDATA' </dev/null | tr -d '\r')\\Android\\Sdk"
  else
    echo "$ANDROID_HOME"
  fi
}

# In WSL, the Android part uses the Windows SDKs, because the Android emulator runs on Windows.
is_wsl() {
  command -v wslpath >/dev/null
}

main "$@"
