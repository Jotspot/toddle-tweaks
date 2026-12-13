#!/bin/bash
# Keeps Toddle Tweaks for Safari up to date on this Mac. Run by the LaunchAgent that
# install-updater.sh sets up, or by hand:  update.sh [--force | --repair]
#   --force   reinstall the latest release even if it is already installed
#   --repair  don't build: make Safari use ~/Applications/Toddle Tweaks.app again (see settle below)
#
# When a newer GitHub release exists it installs it into ~/Applications/Toddle Tweaks.app:
#   MODE=source   (default) builds that release from source with your own signing team, so
#                 Safari loads it without "Allow Unsigned Extensions". Needs Xcode, git and node.
#   MODE=prebuilt downloads the release's unsigned toddle-tweaks-safari-<version>.zip instead.
#                 Safari then needs Develop → "Allow Unsigned Extensions" after every restart.
# Settings come from ~/Library/Application Support/Toddle Tweaks/updater.conf (MODE, TEAM_ID).
set -euo pipefail

# Bump when this script changes: a release's copy replaces the installed one only if it is newer.
UPDATER_VERSION=2

REPO="Jotspot/toddle-tweaks"
SUPPORT="$HOME/Library/Application Support/Toddle Tweaks"
APP="$HOME/Applications/Toddle Tweaks.app"
MODE=source
TEAM_ID=""
IDENTITY=""
# shellcheck disable=SC1091
[ -f "$SUPPORT/updater.conf" ] && . "$SUPPORT/updater.conf"
FORCE=0
REPAIR=0
[ "${1:-}" = "--force" ] && FORCE=1
[ "${1:-}" = "--repair" ] && REPAIR=1
SRC="$SUPPORT/source"
EXT_ID="app.toddletweaks.safari.Extension"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }
notify() { osascript -e "display notification \"$1\" with title \"Toddle Tweaks\"" >/dev/null 2>&1 || true; }

# Is version $1 newer than $2? (numeric x.y.z)
newer() {
  awk -v a="$1" -v b="$2" 'BEGIN { split(a, x, "."); split(b, y, ".");
    for (i = 1; i <= 4; i++) { if (x[i] + 0 > y[i] + 0) exit 0; if (x[i] + 0 < y[i] + 0) exit 1 } exit 1 }'
}

# Leave exactly one copy of the extension for Safari: the one in ~/Applications.
# Xcode registers every app it builds, and in --identity mode its build product is unsigned. When
# macOS picks that copy (same ID and version), Safari hides it, and the next build deletes it:
# either way Toddle Tweaks vanishes from Safari after an update.
APP_ID="${EXT_ID%.Extension}"
# Paths of every copy of the app that LaunchServices knows about.
registered_copies() {
  "$LSREGISTER" -dump 2>/dev/null | awk -v want="$APP_ID" '
    function flush() { if (id == want && p != "") print p; p = ""; id = "" }
    /^-----/ { flush() }
    /^path:/ { sub(/^path:[ \t]*/, ""); sub(/ \(0x[0-9a-fA-F]+\)$/, ""); p = $0 }
    /^identifier:/ { id = $2 }
    END { flush() }'
}
settle() {
  for copy in "$SRC/dist/safari-xcode/build/Build/Products/Release/Toddle Tweaks.app" \
              "$SRC/dist/safari-app/Toddle Tweaks.app"; do
    if [ -d "$copy" ]; then "$LSREGISTER" -u "$copy" >/dev/null 2>&1 || true; fi
  done
  rm -rf "$SRC/dist/safari-xcode/build" "$SRC/dist/safari-app"
  registered_copies | sort -u | while read -r copy; do
    [ "$copy" = "$APP" ] && continue
    log "Forgetting stale copy: $copy"
    for ext in "$copy"/Contents/PlugIns/*.appex; do pluginkit -r "$ext" >/dev/null 2>&1 || true; done
    "$LSREGISTER" -u "$copy" >/dev/null 2>&1 || true
  done
  pluginkit -mAvvv -i "$EXT_ID" 2>/dev/null | sed -n 's/^[[:space:]]*Path = //p' | while read -r p; do
    case "$p" in
      "$APP"/*) ;;
      *) log "Forgetting stale extension: $p"; pluginkit -r "$p" >/dev/null 2>&1 || true ;;
    esac
  done
  "$LSREGISTER" -f "$APP" || true
  for ext in "$APP"/Contents/PlugIns/*.appex; do pluginkit -a "$ext" || true; done
}

if [ "$REPAIR" = 1 ]; then
  [ -d "$APP" ] || { log "No $APP to repair; run update.sh --force"; exit 1; }
  settle
  log "Repaired: Safari should now use $APP"
  exit 0
fi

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
rm -rf "$APP.new"
ditto "$NEW" "$APP.new"
xattr -dr com.apple.quarantine "$APP.new" 2>/dev/null || true
rm -rf "$APP"
mv "$APP.new" "$APP"
settle

# Keep this updater current: take the release's copy if it is a newer UPDATER_VERSION.
# (mv swaps the file, so the copy running now is untouched.)
if [ "$MODE" != prebuilt ] && git -C "$SRC" show "v$LATEST:scripts/safari/update.sh" > "$WORK/update.sh" 2>/dev/null; then
  NEXT=$(sed -n 's/^UPDATER_VERSION=\([0-9]*\).*/\1/p' "$WORK/update.sh")
  if [ -n "$NEXT" ] && [ "$NEXT" -gt "$UPDATER_VERSION" ]; then
    chmod +x "$WORK/update.sh" && mv "$WORK/update.sh" "$SUPPORT/update.sh" && log "Updater updated to version $NEXT"
  fi
fi

log "Installed $LATEST"
notify "Updated to $LATEST. Restart Safari to use it."
