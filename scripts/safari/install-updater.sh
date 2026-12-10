#!/bin/bash
# Installs Toddle Tweaks for Safari on this Mac and checks for updates every day.
#
#   scripts/safari/install-updater.sh --team              # build from source, signed with your Apple Development
#                                                         # certificate (recommended; finds your team ID itself)
#   scripts/safari/install-updater.sh --team ABCDE12345   # the same with a team ID (or a certificate's SHA-1)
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
  *) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

if [ "$MODE" = source ]; then
  for tool in git node xcodebuild; do
    command -v "$tool" >/dev/null || { echo "Needs $tool (install Xcode and Node first)." >&2; exit 1; }
  done
fi

# The team ID (10 characters) is the certificate's "OU" field. Accept nothing (use the first
# Apple Development certificate), a certificate's 40-character SHA-1, or the team ID itself.
team_from_cert() {
  security find-certificate -a -Z -p | awk -v want="$(echo "$1" | tr a-f A-F)" '
    /^SHA-1 hash:/ { h = toupper($3); next }
    /BEGIN CERTIFICATE/ { grab = (h == want); buf = "" }
    grab { buf = buf $0 "\n" }
    /END CERTIFICATE/ && grab { printf "%s", buf; exit }' |
    openssl x509 -noout -subject 2>/dev/null | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p'
}
if [ "$MODE" = source ]; then
  if [ -z "$TEAM_ID" ]; then
    TEAM_ID=$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')
    [ -n "$TEAM_ID" ] || { echo "No Apple Development certificate found. In Xcode → Settings → Accounts, sign in, then Manage Certificates → + → Apple Development." >&2; exit 1; }
  fi
  if echo "$TEAM_ID" | grep -Eq '^[0-9A-Fa-f]{40}$'; then
    HASH=$TEAM_ID
    TEAM_ID=$(team_from_cert "$HASH")
    [ -n "$TEAM_ID" ] || { echo "Couldn't read a team ID from certificate $HASH." >&2; exit 1; }
  fi
  echo "$TEAM_ID" | grep -Eq '^[A-Z0-9]{10}$' || { echo "\"$TEAM_ID\" isn't a team ID (10 letters and digits)." >&2; exit 1; }
  echo "Signing with team $TEAM_ID"
fi

mkdir -p "$SUPPORT" "$HOME/Library/LaunchAgents"
printf 'MODE=%s\nTEAM_ID=%s\n' "$MODE" "$TEAM_ID" > "$SUPPORT/updater.conf"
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
