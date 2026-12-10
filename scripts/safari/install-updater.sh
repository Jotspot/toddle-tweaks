#!/bin/bash
# Installs Toddle Tweaks for Safari on this Mac and checks for updates every day.
#
#   scripts/safari/install-updater.sh --team              # build from source, signed with your Apple Development
#                                                         # certificate (recommended; finds it itself)
#   scripts/safari/install-updater.sh --team <SHA-1>      # the same with a certificate you pick (40 hex characters)
#   scripts/safari/install-updater.sh --team ABCDE12345   # Xcode automatic signing (Apple ID in Xcode → Accounts)
#   scripts/safari/install-updater.sh --prebuilt          # use the unsigned app from each GitHub release
#   scripts/safari/install-updater.sh --uninstall         # remove the daily check (keeps the app)
#
# Then: open ~/Applications/Toddle Tweaks.app once, and turn it on in Safari → Settings → Extensions.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
SUPPORT="$HOME/Library/Application Support/Toddle Tweaks"
LABEL="app.toddletweaks.updater"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

MODE=""
TEAM_ID=""
case "${1:-}" in
  --team) MODE=source; TEAM_ID="${2:-}" ;;
  --prebuilt) MODE=prebuilt ;;
  --uninstall)
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
    rm -f "$PLIST"
    echo "Removed the daily update check. The app stays in ~/Applications."
    exit 0 ;;
  *) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

if [ "$MODE" = source ]; then
  for tool in git node xcodebuild; do
    command -v "$tool" >/dev/null || { echo "Needs $tool (install Xcode and Node first)." >&2; exit 1; }
  done
fi

# --team         → sign with your first Apple Development certificate (no Xcode account needed)
# --team <SHA-1> → sign with that certificate (40 hex characters, from security find-identity)
# --team <TEAMID>→ Xcode automatic signing; needs that team's Apple ID in Xcode → Settings → Accounts
IDENTITY=""
if [ "$MODE" = source ]; then
  IDS=$(security find-identity -v -p codesigning)
  if [ -z "$TEAM_ID" ]; then
    IDENTITY=$(echo "$IDS" | awk '/"Apple Development/ { print $2; exit }')
    [ -n "$IDENTITY" ] || { echo "No Apple Development certificate found. In Xcode → Settings → Accounts, sign in, then Manage Certificates → + → Apple Development." >&2; exit 1; }
  elif echo "$TEAM_ID" | grep -Eq '^[0-9A-Fa-f]{40}$'; then
    IDENTITY=$(echo "$TEAM_ID" | tr a-f A-F)
    echo "$IDS" | grep -q "$IDENTITY" || { echo "No signing certificate $IDENTITY in your keychain (see: security find-identity -v -p codesigning)." >&2; exit 1; }
  elif ! echo "$TEAM_ID" | grep -Eq '^[A-Z0-9]{10}$'; then
    echo "\"$TEAM_ID\" is neither a team ID (10 characters) nor a certificate SHA-1 (40)." >&2; exit 1
  fi
  if [ -n "$IDENTITY" ]; then
    TEAM_ID=""
    echo "Signing with $(echo "$IDS" | awk -v h="$IDENTITY" '$2 == h { sub(/^[^"]*/, ""); print; exit }')"
  else
    echo "Signing with team $TEAM_ID (Xcode automatic signing)"
  fi
fi

mkdir -p "$SUPPORT" "$HOME/Library/LaunchAgents"
printf 'MODE=%s\nTEAM_ID=%s\nIDENTITY=%s\n' "$MODE" "$TEAM_ID" "$IDENTITY" > "$SUPPORT/updater.conf"
cp "$HERE/update.sh" "$SUPPORT/update.sh"
chmod +x "$SUPPORT/update.sh"

# launchd starts with a bare PATH; include Homebrew and the Node that's on PATH now.
NODE_DIR=$(dirname "$(command -v node 2>/dev/null || echo /usr/local/bin/node)")
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$SUPPORT/update.sh</string></array>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>$NODE_DIR:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string></dict>
  <key>RunAtLoad</key><true/>
  <key>StartCalendarInterval</key>
  <dict><key>Hour</key><integer>12</integer><key>Minute</key><integer>17</integer></dict>
  <key>StandardOutPath</key><string>$SUPPORT/update.log</string>
  <key>StandardErrorPath</key><string>$SUPPORT/update.log</string>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
echo "Installing the latest release now (a source build takes a minute or two)…"
/bin/bash "$SUPPORT/update.sh" --force
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo
echo "Done. Next:"
echo "  1. open ~/Applications/Toddle\\ Tweaks.app   (once, so Safari sees it)"
echo "  2. Safari → Settings → Extensions → turn on Toddle Tweaks, and allow it on web.toddleapp.com"
[ "$MODE" = prebuilt ] && echo "  3. Safari → Develop → Allow Unsigned Extensions (needed again after each Safari restart)"
echo "Updates are checked daily and at login; log: $SUPPORT/update.log"
