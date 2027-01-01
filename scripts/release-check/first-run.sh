#!/usr/bin/env bash
#
# first-run.sh - can somebody who has never had this app dictate with it?
#
# Installs the app from the DMG of a release and does what a new user does: open it, allow the
# microphone, switch on Accessibility, tap the right Command key twice, speak, and look for the
# text in another app. The release runs this before it publishes anything.
#
# WHY THIS EXISTS. No version up to 1.0.20 could record on a Mac that was new to it. A release has
# the hardened runtime, because Apple asks for it, and there macOS refuses the microphone WITHOUT
# ASKING unless the app carries the right com.apple.security.device.audio-input. Ours did not. It
# went unnoticed because a local build has no hardened runtime, and because a Mac that has allowed
# the microphone once keeps that. Only a Mac that has never seen the app shows it.
#
# Usage: scripts/release-check/first-run.sh <path to the .dmg>
DMG="${1:?usage: first-run.sh <path to the .dmg>}"
. "$(dirname "$0")/lib.sh"

TEXT="Hello from a Mac that has never seen this app."
python3 "$HERE/server.py" 8099 "$TEXT" "$WORK/request" &
SERVER=$!
trap 'kill "$SERVER" 2>/dev/null || true; pkill -x "Nockerl Voice" || true; pkill -x TextEdit || true' EXIT

# The welcome window has one "Grant" button for each permission that is missing. After a "no" it
# says "Open settings" instead, and that is never what we want to see here.
missing_permissions() {
  local seen; seen="$("$UI" read "$ID")"
  grep -qF "Welcome to Nockerl Voice" <<<"$seen" && ! grep -q '^AXButton: Open settings$' <<<"$seen" \
    && [[ "$(grep -c '^AXButton: Grant$' <<<"$seen")" -eq "$1" ]]
}
in_front() { lsappinfo info -only bundleid "$(lsappinfo front)" | grep -qF "$1"; }

# What macOS decides stands in its log. The words on the screen can't be the test, every macOS has others.
asks_for_microphone() {
  sudo log show --last 1m --style compact --predicate 'process == "tccd" and eventMessage contains "AUTHREQ_PROMPTING"' \
    | grep kTCCServiceMicrophone | grep -qF "$ID"
}
# Writes a yes into the list of permissions. That only works where the system protection of macOS is
# off, like on these machines.
write_yes() {
  sudo sqlite3 "$1/Library/Application Support/com.apple.TCC/TCC.db" \
    "insert or replace into access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, flags)
     values ('$2', '$ID', 0, 2, 2, 1, 'UNUSED', 0)"
}
# The virtual Intel machines of GitHub leave out two windows, for every app: the question for the
# microphone, and TextEdit.
virtual_intel() { [[ "$(uname -m)" == x86_64 ]]; }

echo "Install, like after a download"
# A browser marks what it downloads. Because of that mark, macOS checks the app and asks once
# before it opens it, so this looks at the notarization, too. On a copy, the DMG stays as it is.
MARK="$(printf '%x' "$(date +%s)");Safari;"
cp "$DMG" "$WORK/download.dmg"
xattr -w com.apple.quarantine "0081;$MARK" "$WORK/download.dmg"
install_from "$WORK/download.dmg"
# The Finder and Homebrew add to the mark that somebody has put the app into its place. Without
# that, macOS runs it from a hidden folder, where it can't update itself.
xattr -w com.apple.quarantine "0181;$MARK" "$APP"
wait_for "a transcription server answers" curl -fs http://127.0.0.1:8099/health
defaults write "$ID" localEndpoint http://127.0.0.1:8099
defaults write "$ID" defaultEngine custom
open "$APP" &   # comes back when somebody has answered the question
# macOS looks through the whole app before it asks. That takes two seconds, but 45 on a virtual Intel
# machine, and more than two minutes once.
TRIES=240 wait_for "macOS has checked the app" shows com.apple.coreservices.uiagent "Apple checked it for malicious software and none was detected"
"$UI" press com.apple.coreservices.uiagent Open

echo "Allow the microphone"
wait_for "the welcome window opens" shows "$ID" "Welcome to Nockerl Voice"
wait_for "it asks for both permissions" missing_permissions 2
"$UI" press "$ID" Grant   # the last of the two, Microphone
wait_for "macOS asks for the microphone" asks_for_microphone
if virtual_intel; then write_yes "$HOME" kTCCServiceMicrophone; else wait_for "somebody allows it" "$UI" press com.apple.UserNotificationCenter Allow; fi
virtual_intel || wait_for "the app has the microphone" missing_permissions 1

# A person does this in System Settings, and no program is allowed to.
echo "Switch on Accessibility"
pkill -x "Nockerl Voice"
write_yes "" kTCCServiceAccessibility
sudo killall tccd
sleep 2
open "$APP"
wait_for "the app has both permissions" missing_permissions 0
"$UI" press "$ID" "Get started"
wait_for "the welcome window closes" hides "$ID" "Welcome to Nockerl Voice"

echo "Dictate"
: > "$WORK/note.txt"
open -a TextEdit "$WORK/note.txt"
wait_for "another app is in front" in_front com.apple.TextEdit
virtual_intel || wait_for "with a window to write into" shows com.apple.TextEdit note.txt
sleep 2
# Like a person who tries again when nothing happens. This machine is slow, and then the two taps
# can be more than the 0.35 seconds apart that make a double tap.
recording() { shows "$ID" "Recording, 0:"; }
start_recording() { recording && return; "$UI" tap 2; sleep 1; recording; }
stop_recording() { recording || return 0; "$UI" tap 1; sleep 1; ! recording; }
wait_for "a double tap starts the recording" start_recording
say "This is the first dictation on this Mac."
wait_for "a tap stops it" stop_recording
virtual_intel || wait_for "the text arrives in the other app" shows com.apple.TextEdit "$TEXT"
wait_for "the server was sent a recording" test -s "$WORK/request"
"$UI" press "$ID" History
wait_for "the text is in the history" shows "$ID" "$TEXT"
wait_for "it can look for updates" grep -q "up to date\|background check FOUND" "$HOME/Library/Logs/NockerlVoice/debug.log"

echo "Somebody who has never had this app can dictate with it."
