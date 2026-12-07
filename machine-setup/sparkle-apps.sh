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

# "App bundle name|Sparkle feed URL"
SPARKLE_APPS=(
  "Rex|https://blob.superlogical.com/public/rex-app/stable/appcast.xml"
  "Link Opener|https://coolasspuppy.com/link-opener-updates"
  "Mail Notifier|https://coolasspuppy.com/mail-notifier-updates"
  "MeetingNotifier|https://coolasspuppy.com/meeting-notifier-updates"
)

# Prints the DMG URL with the highest version in a Sparkle feed.
latest_dmg() {
  curl -fsSL "$1" | grep -oE 'url="https://[^"]*\.dmg"' | cut -d'"' -f2 | sort -V | tail -1
}

# install_sparkle_app NAME FEED
install_sparkle_app() {
  local name="$1" feed="$2" url tmp status=0
  url="$(latest_dmg "$feed")"
  if [[ -z "$url" ]]; then
    echo "No DMG found in $feed" >&2
    return 1
  fi
  tmp="$(mktemp -d)"
  curl -fsSL "$url" -o "$tmp/app.dmg"
  hdiutil attach -nobrowse -readonly -quiet -mountpoint "$tmp/mnt" "$tmp/app.dmg"
  ditto "$tmp/mnt/$name.app" "$APPS_DIR/$name.app" || status=$?
  hdiutil detach -quiet "$tmp/mnt" || true
  rm -rf "$tmp"
  return "$status"
}

for entry in "${SPARKLE_APPS[@]}"; do
  name="${entry%%|*}"
  feed="${entry#*|}"
  if [[ -d "$APPS_DIR/$name.app" ]]; then
    ok "$name already installed"
  else
    step "$name" install_sparkle_app "$name" "$feed"
  fi
done
