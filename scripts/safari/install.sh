#!/bin/bash
# Installs Toddle Tweaks for Safari without cloning the repo:
#
#   curl -fsSL https://raw.githubusercontent.com/Jotspot/toddle-tweaks/main/scripts/safari/install.sh | bash
#
# Pass options after "bash -s --", e.g. a certificate or team, or the unsigned app:
#   curl -fsSL …/install.sh | bash -s -- --team <SHA-1 or TEAMID>
#   curl -fsSL …/install.sh | bash -s -- --prebuilt
#   curl -fsSL …/install.sh | bash -s -- --uninstall
# With no options it signs with your first Apple Development certificate (same as --team).
set -euo pipefail

BASE="https://raw.githubusercontent.com/Jotspot/toddle-tweaks/${TT_REF:-main}/scripts/safari"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

for f in install-updater.sh update.sh; do
  curl -fsSL "$BASE/$f" -o "$TMP/$f"
done
chmod +x "$TMP/install-updater.sh" "$TMP/update.sh"

[ $# -gt 0 ] || set -- --team
"$TMP/install-updater.sh" "$@"
