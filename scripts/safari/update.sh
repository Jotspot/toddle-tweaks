#!/bin/bash
# Keeps Toddle Tweaks for Safari up to date on this Mac. Run by the LaunchAgent that
# install-updater.sh sets up, or by hand:  update.sh [--force]
#
# When a newer GitHub release exists it installs it into ~/Applications/Toddle Tweaks.app:
#   MODE=source   (default) builds that release from source with your own signing team, so
#                 Safari loads it without "Allow Unsigned Extensions". Needs Xcode, git and node.
#   MODE=prebuilt downloads the release's unsigned toddle-tweaks-safari-<version>.zip instead.
#                 Safari then needs Develop → "Allow Unsigned Extensions" after every restart.
# Settings come from ~/Library/Application Support/Toddle Tweaks/updater.conf (MODE, TEAM_ID).
set -euo pipefail

REPO="Jotspot/toddle-tweaks"
SUPPORT="$HOME/Library/Application Support/Toddle Tweaks"
APP="$HOME/Applications/Toddle Tweaks.app"
MODE=source
TEAM_ID=""
IDENTITY=""
# shellcheck disable=SC1091
[ -f "$SUPPORT/updater.conf" ] && . "$SUPPORT/updater.conf"
FORCE=0
[ "${1:-}" = "--force" ] && FORCE=1

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }
notify() { osascript -e "display notification \"$1\" with title \"Toddle Tweaks\"" >/dev/null 2>&1 || true; }

# Is version $1 newer than $2? (numeric x.y.z)
newer() {
  awk -v a="$1" -v b="$2" 'BEGIN { split(a, x, "."); split(b, y, ".");
    for (i = 1; i <= 4; i++) { if (x[i] + 0 > y[i] + 0) exit 0; if (x[i] + 0 < y[i] + 0) exit 1 } exit 1 }'
}

LATEST=$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" \
  | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p' | head -1)
[ -n "$LATEST" ] || { log "Could not read the latest release (offline?)"; exit 0; }
INSTALLED=0
if [ -f "$APP/Contents/Info.plist" ]; then
  INSTALLED=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist" 2>/dev/null) || INSTALLED=0
fi

if [ "$FORCE" = 0 ] && ! newer "$LATEST" "$INSTALLED"; then
  log "Up to date ($INSTALLED)"
  exit 0
fi
log "Updating $INSTALLED → $LATEST ($MODE)"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

if [ "$MODE" = prebuilt ]; then
  ZIP="$WORK/tt.zip"
  curl -fsSL -o "$ZIP" "https://github.com/$REPO/releases/download/v$LATEST/toddle-tweaks-safari-$LATEST.zip"
  ditto -x -k "$ZIP" "$WORK"
  NEW="$WORK/Toddle Tweaks.app"
else
  if [ -n "$IDENTITY" ]; then SIGN=(--identity "$IDENTITY")
  elif [ -n "$TEAM_ID" ]; then SIGN=(--team "$TEAM_ID")
  else log "No IDENTITY or TEAM_ID in $SUPPORT/updater.conf"; exit 1
  fi
  SRC="$SUPPORT/source"
  if [ ! -d "$SRC/.git" ]; then
    git clone --quiet "https://github.com/$REPO.git" "$SRC"
  fi
  git -C "$SRC" fetch --quiet --tags --force origin
  git -C "$SRC" reset --quiet --hard
  git -C "$SRC" clean --quiet -fd
  git -C "$SRC" checkout --quiet --force "v$LATEST"
  # Releases tagged before the Safari build (or before --identity) existed: borrow main's scripts.
  if ! grep -q -- '--identity' "$SRC/scripts/safari/build-app.sh" 2>/dev/null; then
    git -C "$SRC" checkout --quiet origin/main -- scripts/build.mjs scripts/build-changelog.mjs scripts/safari
  fi
  "$SRC/scripts/safari/build-app.sh" "${SIGN[@]}"
  NEW="$SRC/dist/safari-app/Toddle Tweaks.app"
fi

[ -d "$NEW" ] || { log "Build produced no app"; exit 1; }
mkdir -p "$HOME/Applications"
rm -rf "$APP"
ditto "$NEW" "$APP"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

# Tell macOS about the new copy so Safari picks up the updated extension.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" || true
for ext in "$APP"/Contents/PlugIns/*.appex; do pluginkit -a "$ext" || true; done

log "Installed $LATEST"
notify "Updated to $LATEST. Restart Safari to use it."
