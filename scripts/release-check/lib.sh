#!/usr/bin/env bash
#
# lib.sh - what first-run.sh and update.sh have in common. SOURCE this, do not execute it.
#
# ONLY FOR A MACHINE OF GITHUB, which is new for every run. These checks put the app into
# /Applications, change the permissions of macOS, and end the app without asking.
set -euo pipefail

if [[ "${GITHUB_ACTIONS:-}" != true ]]; then
  echo "error: this is only for a machine of GitHub. On yours it would replace the app you use." >&2
  exit 1
fi

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d)"
UI="$WORK/ui"
APP="/Applications/Nockerl Voice.app"
ID=com.dizyx.nockerlvoice
swiftc "$HERE/ui.swift" -o "$UI"

# Tries a command 60 times, which is at least 30 seconds, or as often as TRIES says. If it never
# works, this is where the release stops.
wait_for() {
  local what="$1"; shift
  for _ in $(seq "${TRIES:-60}"); do
    if "$@" >/dev/null 2>&1; then echo "  ok  $what"; return; fi
    sleep 0.5
  done
  echo "::error::This does not happen: $what"
  echo "--- the windows of the app:"; "$UI" read "$ID" || true
  echo "--- the questions of macOS:"; "$UI" read com.apple.coreservices.uiagent || true
  echo "--- its log:"; tail -20 "$HOME/Library/Logs/NockerlVoice/debug.log" || true
  echo "--- what macOS says about its permissions:"
  sudo log show --last 3m --style compact --predicate 'process == "tccd"' 2>/dev/null \
    | grep "$ID" | grep -E 'requires|denied' | cut -c1-300 | tail -5 || true
  exit 1
}

# Puts the app from a DMG into /Applications.
install_from() {
  rm -rf "$APP"
  mkdir -p "$WORK/image"
  hdiutil attach -quiet -nobrowse -readonly -mountpoint "$WORK/image" "$1"
  ditto "$WORK/image/Nockerl Voice.app" "$APP"
  hdiutil detach -quiet "$WORK/image"
}

shows() { "$UI" read "$1" | grep -qF -- "$2"; }
hides() { "$UI" read "$1" | grep -q . && ! shows "$1" "$2"; }
