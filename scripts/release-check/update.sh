#!/usr/bin/env bash
#
# update.sh - does this release reach everybody who has the app, and will the next one?
#
#   1. The version that is out now updates itself to this one, and keeps its permissions.
#   2. This one updates itself to the next, with one click on Install.
#   3. This one refuses a download that is not signed with our key.
#   4. This one stays quiet when it can't get the feed.
#
# WHY THIS EXISTS. The updater inside a release is what installs every release after it. If it is
# broken, no update can repair that, and everybody would have to download the app again by hand.
#
# The app looks for updates on https://nockerl.ai and nowhere else. So this machine plays
# nockerl.ai for a minute, with a certificate of its own.
#
# Runs after first-run.sh on the same machine, so the app has its permissions like at a user's.
#
# Usage: scripts/release-check/update.sh <path to the .dmg> <path to its appcast.xml>
#        OLD=1.0.17 scripts/release-check/update.sh ...    from another version than the last one
DMG="${1:?usage: update.sh <path to the .dmg> <path to its appcast.xml>}"
FEED="${2:?usage: update.sh <path to the .dmg> <path to its appcast.xml>}"
. "$(dirname "$0")/lib.sh"

LOG="$HOME/Library/Logs/NockerlVoice/debug.log"
RELEASES=https://github.com/dizyx/nockerl-voice/releases
SITE="$WORK/site/nockerl-voice"
mkdir -p "$SITE"
cp /etc/hosts "$WORK/hosts"
trap 'pkill -x "Nockerl Voice" || true; sudo pkill -f release-check/site.py || true; sudo cp "$WORK/hosts" /etc/hosts' EXIT

field() { sed -n "s:.*<sparkle\:$1>\(.*\)</sparkle\:$1>.*:\1:p" "$FEED"; }
VERSION="$(field shortVersionString)"
BUILD="$(field version)"
if [[ -z "${OLD:-}" ]]; then OLD="$(curl -fsSLo /dev/null -w '%{url_effective}' "$RELEASES/latest")"; OLD="${OLD##*/v}"; fi

# Puts an update on our nockerl.ai: always this DMG, with this version, build number and signature.
offer() {
  cp "$DMG" "$SITE/update.dmg"
  sed -E -e "s:<title>[0-9.]+<:<title>$1<:" -e "s:(<sparkle\:shortVersionString>)[^<]+:\1$1:" -e "s:(<sparkle\:version>)[^<]+:\1$2:" \
    -e "s#url=\"[^\"]+\"#url=\"https://nockerl.ai/nockerl-voice/update.dmg\"#" -e "s#edSignature=\"[^\"]+\"#edSignature=\"$3\"#" \
    "$FEED" > "$SITE/appcast.xml"
}
signature_in() { sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' "$1"; }
start_again() { pkill -x "Nockerl Voice" || true; sleep 2; : > "$LOG"; open "$APP"; }
runs_build() { [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")" == "$1" ]] && pgrep -qx "Nockerl Voice"; }
logged() { grep -qF -- "$1" "$LOG"; }

openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=nockerl.ai" \
  -addext "subjectAltName=DNS:nockerl.ai" -addext "extendedKeyUsage=serverAuth" \
  -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain "$WORK/cert.pem"
curl -fsSL -o "$WORK/old.dmg" "$RELEASES/download/v$OLD/NockerlVoice-$OLD.dmg"
curl -fsSL -o "$WORK/old.xml" "$RELEASES/download/v$OLD/appcast.xml"
sudo python3 "$HERE/site.py" "$WORK/site" "$WORK/cert.pem" "$WORK/key.pem" 2>"$WORK/site.log" &
printf '127.0.0.1 nockerl.ai\n::1 nockerl.ai\n' | sudo tee -a /etc/hosts >/dev/null
sudo dscacheutil -flushcache
sudo killall -HUP mDNSResponder
offer "$VERSION" "$BUILD" "$(signature_in "$FEED")"
wait_for "this machine plays nockerl.ai" curl -fs https://nockerl.ai/nockerl-voice/appcast.xml

echo "From $OLD to this version ($VERSION, build $BUILD)"
install_from "$WORK/old.dmg"
start_again
# Up to 1.0.21, the app forgot the first click on Install. So this one clicks until it is done.
downloaded() {
  "$UI" read "$ID" | grep -qx 'AXButton: Restart to update' && return
  "$UI" press "$ID" Install || "$UI" press "$ID" "Update to $VERSION" || true
  return 1
}
wait_for "it finds the update and downloads it" downloaded
: > "$LOG"
"$UI" press "$ID" "Restart to update"
wait_for "the new version runs" runs_build "$BUILD"
wait_for "it still has Accessibility, so the hotkey works" logged "hotkey: active defaultTap"
wait_for "macOS accepts it" spctl -a "$APP"

echo "From this version to the next"
offer 9.9.9 $((BUILD + 1000)) "$(signature_in "$FEED")"
start_again
wait_for "it finds the update" "$UI" press "$ID" "Update to 9.9.9"
wait_for "it asks" "$UI" press "$ID" Install
wait_for "one click is enough" shows "$ID" "Restart to update"
BEFORE="$(pgrep -x "Nockerl Voice")"
restarted() { local now; now="$(pgrep -x "Nockerl Voice")" && [[ "$now" != "$BEFORE" ]]; }
"$UI" press "$ID" "Restart to update"
wait_for "it installs it and starts again" restarted

echo "A download that is not signed with our key"
offer 9.9.9 $((BUILD + 1000)) "$(signature_in "$WORK/old.xml")"   # a real signature, of another file
start_again
wait_for "it finds it" "$UI" press "$ID" "Update to 9.9.9"
wait_for "it asks" "$UI" press "$ID" Install
wait_for "it refuses it" shows "$ID" "Update failed"
wait_for "because of the signature" logged "improperly signed"
wait_for "the version stays" runs_build "$BUILD"

echo "Without a feed"
# Not by switching the server off: then macOS takes the real address from another record of the
# DNS, and the app would find the real nockerl.ai after all.
rm "$SITE/appcast.xml"
start_again
wait_for "it looks for it in vain" logged "An error occurred in retrieving update information"
sleep 3
wait_for "it says nothing about that" hides "$ID" "Update failed"

echo "This release reaches everybody who has the app, and so will the next one."
