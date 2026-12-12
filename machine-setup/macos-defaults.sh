#!/usr/bin/env bash
# Applies Prashant's macOS settings: Dock, Finder, trackpad, windows, region,
# login items, default browser and power.
# The values were read from the MacBook Air in December 2026. Safe to rerun.
#
# Display resolution and arrangement are not set here. They depend on the
# displays attached to each Mac, and both current displays use the macOS
# default scaling.
#
# Runs under macOS's stock bash 3.2. Keep it free of bash 4+ features.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$SCRIPT_DIR/lib.sh"

APPS_DIR="${APPS_DIR:-/Applications}"

# Dock apps, left to right. Apps that are not installed are skipped.
DOCK_APPS=(
  "/System/Applications/Messages.app"
  "/System/Applications/Music.app"
  "$APPS_DIR/WhatsApp.app"
  "$APPS_DIR/Google Chrome.app"
  "$APPS_DIR/Grok Bot.app"
  "$APPS_DIR/ChatGPT.app"
  "$APPS_DIR/Claude.app"
  "$APPS_DIR/Antigravity.app"
  "$APPS_DIR/Amp.app"
  "$APPS_DIR/Rex.app"
  "$APPS_DIR/Notion.app"
)

# Apps that start at login. Apps that are not installed are skipped. Pure Paste
# comes from the Mac App Store, which is installed by hand.
LOGIN_ITEMS=(
  "$APPS_DIR/Pure Paste.app"
  "$APPS_DIR/MeetingNotifier.app"
  "$APPS_DIR/CleanShot X.app"
  "$APPS_DIR/Google Drive.app"
  "$APPS_DIR/Mail Notifier.app"
  "$APPS_DIR/SyncBar.app"
  "$APPS_DIR/HoldMyNotes.app"
  "$APPS_DIR/Brain.fm.app"
  "$APPS_DIR/Tailscale.app"
  "$APPS_DIR/Claude.app"
  "$APPS_DIR/Mate Translate.app"
  "$APPS_DIR/Link Opener.app"
)

set_dock() {
  defaults write com.apple.dock autohide -bool true
  defaults write com.apple.dock tilesize -int 54
  defaults write com.apple.dock magnification -bool true
  defaults write com.apple.dock largesize -int 80
  defaults write com.apple.dock show-recents -bool false

  dockutil --remove all --no-restart
  local app
  for app in "${DOCK_APPS[@]}"; do
    if [[ -d "$app" ]]; then dockutil --add "$app" --no-restart; fi
  done
  dockutil --add "$HOME/Downloads" --view auto --display stack --sort name --section others --no-restart
}

set_finder() {
  defaults write com.apple.finder FXPreferredViewStyle -string clmv
  defaults write com.apple.finder ShowStatusBar -bool false
  defaults write com.apple.finder ShowHardDrivesOnDesktop -bool false
  defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
  defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool false
  # New Finder windows open Google Drive once it is signed in.
  if [[ -d "$HOME/My Drive" ]]; then
    defaults write com.apple.finder NewWindowTarget -string PfLo
    defaults write com.apple.finder NewWindowTargetPath -string "file://${HOME// /%20}/My%20Drive/"
  fi
}

set_input_and_windows() {
  # Tap to click, two-finger right click, no three-finger drag.
  defaults write com.apple.AppleMultitouchTrackpad Clicking -bool true
  defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
  defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
  defaults write com.apple.AppleMultitouchTrackpad TrackpadRightClick -bool true
  defaults write com.apple.AppleMultitouchTrackpad TrackpadThreeFingerDrag -bool false

  defaults write NSGlobalDomain AppleShowScrollBars -string WhenScrolling
  defaults write NSGlobalDomain AppleMiniaturizeOnDoubleClick -bool false
  # Clicking the wallpaper does not hide windows; tiled windows have no gaps.
  defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
  defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false
}

set_region_and_menu_bar() {
  # US English with metric units.
  defaults write NSGlobalDomain AppleLocale -string en_US
  defaults write NSGlobalDomain AppleMeasurementUnits -string Centimeters
  defaults write NSGlobalDomain AppleMetricUnits -bool true
  defaults write NSGlobalDomain AppleTemperatureUnit -string Celsius
  # Menu bar clock: day of the week and AM/PM.
  defaults write com.apple.menuextra.clock ShowDayOfWeek -bool true
  defaults write com.apple.menuextra.clock ShowAMPM -bool true
  defaults write com.apple.menuextra.clock ShowDate -int 0
}

set_behavior() {
  defaults write NSGlobalDomain com.apple.trackpad.forceClick -bool false
  # Switching to an app does not jump to a Space with its windows.
  defaults write NSGlobalDomain AppleSpacesSwitchOnActivate -bool false
  # Screen saver after 2 minutes.
  defaults -currentHost write com.apple.screensaver idleTime -int 120
  # The Fn key starts dictation.
  defaults write com.apple.HIToolbox AppleFnUsageType -int 3
}

set_login_items() {
  local paths names app
  # Some login items report no path, so match on name as well.
  paths="$(osascript -e 'tell application "System Events" to get the path of every login item')"
  names=", $(osascript -e 'tell application "System Events" to get the name of every login item'), "
  for app in "${LOGIN_ITEMS[@]}"; do
    [[ -d "$app" ]] || continue
    case "$paths" in *"$app"*) continue ;; esac
    case "$names" in *", $(basename "$app" .app), "*) continue ;; esac
    osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"$app\", hidden:false}"
  done
}

chrome_is_default_browser() {
  defaults read com.apple.LaunchServices/com.apple.launchservices.secure LSHandlers 2>/dev/null \
    | grep -B1 'LSHandlerURLScheme = https;' | grep -q com.google.chrome
}

set_power() {
  # On power: never sleep, display off after 5 minutes, wake for network access.
  sudo pmset -c sleep 0 displaysleep 5 womp 1
  if pmset -g batt | grep -q InternalBattery; then
    sudo pmset -b displaysleep 3
  fi
}

missing=""
for app in "${DOCK_APPS[@]}"; do
  if [[ ! -d "$app" ]]; then missing="$missing $(basename "$app" .app),"; fi
done

step "Dock" set_dock
if [[ -n "$missing" ]]; then note "  Not in the Dock because not installed:${missing%,}"; fi
step "Finder" set_finder
step "Trackpad, scroll bars and windows" set_input_and_windows
step "Region and menu bar clock" set_region_and_menu_bar
step "Force Click, Spaces, screen saver and Fn key" set_behavior
step "Login items" set_login_items

if [[ -d "$APPS_DIR/Google Chrome.app" ]] && ! chrome_is_default_browser; then
  note "Confirm Chrome as the default browser in the dialog that opens."
  open -a "Google Chrome" --args --make-default-browser || record_failure "Default browser"
fi

note "Power settings need your admin password."
if sudo -v; then
  step "Power" set_power
else
  fail "Power"
  record_failure "Power (no admin rights)"
fi

killall Dock Finder SystemUIServer >/dev/null 2>&1 || true
note "Some trackpad settings take effect after you log out and back in."

report_failures
