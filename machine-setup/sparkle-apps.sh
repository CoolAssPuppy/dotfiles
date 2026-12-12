#!/usr/bin/env bash
# Installs apps that are not in Homebrew from their Sparkle update feeds.
# Each app updates itself after the first install, so an app that is already
# in /Applications is left alone.
#
# Runs under macOS's stock bash 3.2 on a fresh machine. Keep it free of bash 4+
# features.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$SCRIPT_DIR/lib.sh"

APPS_DIR="${APPS_DIR:-/Applications}"

# "App bundle name|Apple developer Team ID|Sparkle feed URL"
# An app is installed only if it is signed by that Team ID and Gatekeeper
# accepts it as notarized, so a changed feed or download cannot install
# someone else's app.
SPARKLE_APPS=(
  "Rex|AG92C3PT77|https://blob.superlogical.com/public/rex-app/stable/appcast.xml"
  "Link Opener|955GSY56UT|https://coolasspuppy.com/link-opener-updates"
  "Mail Notifier|955GSY56UT|https://coolasspuppy.com/mail-notifier-updates"
  "MeetingNotifier|955GSY56UT|https://coolasspuppy.com/meeting-notifier-updates"
)

# Prints the DMG URL with the highest version in a Sparkle feed.
latest_dmg() {
  curl -fsSL "$1" | grep -oE 'url="https://[^"]*\.dmg"' | cut -d'"' -f2 | sort -V | tail -1
}

# verify_app APP TEAM_ID: signature intact, signed by TEAM_ID, notarized.
verify_app() {
  local app="$1" expected="$2" team
  codesign --verify --deep --strict "$app" || return 1
  team="$(codesign -dv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')"
  if [[ "$team" != "$expected" ]]; then
    echo "$app is signed by Team ID '$team', expected '$expected'" >&2
    return 1
  fi
  spctl --assess --type execute "$app" || return 1
}

# install_sparkle_app NAME TEAM_ID FEED
install_sparkle_app() {
  local name="$1" team="$2" feed="$3" url tmp status=0
  url="$(latest_dmg "$feed")"
  if [[ -z "$url" ]]; then
    echo "No DMG found in $feed" >&2
    return 1
  fi
  tmp="$(mktemp -d)"
  curl -fsSL "$url" -o "$tmp/app.dmg"
  hdiutil attach -nobrowse -readonly -quiet -mountpoint "$tmp/mnt" "$tmp/app.dmg"
  if verify_app "$tmp/mnt/$name.app" "$team"; then
    ditto "$tmp/mnt/$name.app" "$APPS_DIR/$name.app" || status=$?
  else
    status=1
  fi
  hdiutil detach -quiet "$tmp/mnt" || true
  rm -rf "$tmp"
  return "$status"
}

for entry in "${SPARKLE_APPS[@]}"; do
  name="${entry%%|*}"
  rest="${entry#*|}"
  team="${rest%%|*}"
  feed="${rest#*|}"
  if [[ -d "$APPS_DIR/$name.app" ]]; then
    ok "$name already installed"
  else
    step "$name" install_sparkle_app "$name" "$team" "$feed"
  fi
done

report_failures
