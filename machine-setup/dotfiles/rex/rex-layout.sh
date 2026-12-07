#!/bin/bash
# Opens a Rex window with the preferred layout:
# Left half: one tall pane | Right half: two stacked panes
#
# Layout:
# +----------+----------+
# |          |   top    |
# |   left   +----------+
# |          |  bottom  |
# +----------+----------+
#
# Usage: ~/.config/rex/rex-layout.sh
# Tip: assign this to a macOS keyboard shortcut or add to Login Items.
set -euo pipefail

open -a Rex

# Wait for the Rex server to accept commands (up to 5 seconds).
for _ in $(seq 20); do
  rex ls >/dev/null 2>&1 && break
  sleep 0.25
done

left=$(rex window new --json | grep -o '"block:[^"]*"' | head -1 | tr -d '"')
right=$(rex split -b "$left" --split=right --focus=false)
rex split -b "$right" --split=below --focus=false >/dev/null
rex focus "$left"
