#!/usr/bin/env bash
#
# check-universal.sh - fail unless every program in an app runs on Apple silicon AND on Intel.
#
# WHY THIS EXISTS. 1.0.18 was built for Apple silicon only, and nothing noticed before it was
# out. The project asks for both, but `xcodebuild archive` without a -destination takes the
# first one it finds, and on a build machine that is "My Mac, arm64". Xcode 16.2 still built
# both that way, 16.4 does not. On an Intel Mac, an update like that replaces a working app
# with one that does not start, and an app that does not start cannot update itself again.
#
# Usage: scripts/check-universal.sh "<path to the .app>"
set -euo pipefail

APP="${1:?usage: check-universal.sh <path to the .app>}"
[[ -d "$APP" ]] || { echo "error: there is no app at $APP" >&2; exit 1; }

checked=0
missing=0
while IFS= read -r -d '' file; do
  # Everything that is no program (pictures, fonts, plists) makes lipo fail. That is the filter.
  archs="$(lipo -archs "$file" 2>/dev/null)" || continue
  checked=$((checked + 1))
  for want in arm64 x86_64; do
    if [[ " $archs " != *" $want "* ]]; then
      echo "::error::${file#"$APP"/} does not run on $want, only on: $archs" >&2
      missing=1
    fi
  done
done < <(find "$APP" -type f -print0)

# An empty result is a broken check, not a good app.
if [[ "$checked" -eq 0 ]]; then echo "error: found no program in $APP" >&2; exit 1; fi
if [[ "$missing" -ne 0 ]]; then exit 1; fi
echo "All $checked programs in the app run on Apple silicon and on Intel."
