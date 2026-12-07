#!/usr/bin/env bash
# Native SDK setup; deliberately does not boot devices or run application tests.
set -euo pipefail

# Matches the MacBook Air SDK in December 2026. The apps compile against
# API 35 (the shared UI library), 36 (TripMaster, Recto) and 37 (FutureNerds). Recto builds
# native code with NDK 27.3 and CMake 3.22.1.
ANDROID_PACKAGES=(
  'cmdline-tools;latest' 'platform-tools' 'emulator'
  'platforms;android-35' 'platforms;android-36' 'platforms;android-37.0'
  'build-tools;35.0.0' 'build-tools;36.0.0' 'build-tools;36.1.0' 'build-tools;37.0.0'
  'ndk;27.3.13750724' 'cmake;3.22.1' 'sources;android-36'
  'system-images;android-36;google_apis_playstore;arm64-v8a'
  'system-images;android-36.1;google_apis_playstore;arm64-v8a'
)

case "${1:-}" in
  --plan)
    echo 'Xcode and iOS Simulator runtime: install through Xcode; licenses are interactive.'
    echo 'Android licenses: interactive sdkmanager --licenses.'
    echo "SDK: ${ANDROID_PACKAGES[*]}"
    echo 'AVD: Pixel_9_Pro_XL, Recto_Pixel, Medium_Phone_API_36.1 (ARM64 Play Store images); no emulator is started.'
    exit 0 ;;
  '') ;;
  *) echo 'Usage: setup-mobile.sh [--plan]' >&2; exit 2 ;;
esac
if ! xcodebuild -version >/dev/null 2>&1; then
  echo 'Install full Xcode, open it, accept its license and install the iOS platform.' >&2
  echo 'Then select it: sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer' >&2
  exit 1
fi
export JAVA_HOME="$(brew --prefix openjdk@21)/libexec/openjdk.jdk/Contents/Home"
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
command -v sdkmanager >/dev/null || { echo 'Run dev-install.sh first; Android command-line tools are missing.' >&2; exit 1; }
mkdir -p "$ANDROID_HOME"
echo 'Review the Android SDK licenses. This step needs your input.'
sdkmanager --sdk_root="$ANDROID_HOME" --licenses
sdkmanager --sdk_root="$ANDROID_HOME" "${ANDROID_PACKAGES[@]}"
avdmanager_path="$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager"
avd_home="${ANDROID_AVD_HOME:-$HOME/.android/avd}"

# create_avd NAME DISPLAY_NAME DEVICE API RAM_MB DATA_SIZE
create_avd() {
  local name="$1" display="$2" device="$3" api="$4" ram="$5" data="$6" config key
  if "$avdmanager_path" list avd -c | grep -qx "$name"; then return 0; fi
  printf 'no\n' | "$avdmanager_path" create avd --name "$name" --device "$device" \
    --package "system-images;android-$api;google_apis_playstore;arm64-v8a"
  config="$avd_home/$name.avd/config.ini"
  [[ -f "$config" ]] || return 0
  for key in avd.ini.displayname hw.ramSize disk.dataPartition.size hw.keyboard showDeviceFrame; do
    sed -i '' "/^$key=/d" "$config"
  done
  printf '%s\n' "avd.ini.displayname=$display" "hw.ramSize=$ram" \
    "disk.dataPartition.size=$data" 'hw.keyboard=yes' 'showDeviceFrame=yes' >> "$config"
}
create_avd Pixel_9_Pro_XL 'Pixel 9 Pro XL' pixel_9_pro_xl 36 2048 6G
create_avd Recto_Pixel 'Recto Pixel' pixel_9_pro_xl 36 3072 16G
create_avd Medium_Phone_API_36.1 'Medium Phone API 36.1' medium_phone 36.1 2048 6G
xcrun simctl list runtimes
if ! xcrun simctl list runtimes | grep -q 'iOS.*com.apple.CoreSimulator'; then
  echo 'No iOS Simulator runtime installed. In Xcode Settings, install an iOS runtime, then rerun this script.' >&2
  exit 1
fi
echo 'SDKs are installed. No simulator, emulator, database, or app was started.'
