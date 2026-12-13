#!/bin/bash
# Builds "Toddle Tweaks.app" (a macOS app that carries the Safari web extension). macOS + Xcode only.
#
#   scripts/safari/build-app.sh --identity <SHA-1>  # sign with a certificate in your keychain; no Xcode account needed
#   scripts/safari/build-app.sh --team ABCDE12345   # Xcode automatic signing (Apple ID signed in to Xcode → Accounts)
#   scripts/safari/build-app.sh --adhoc             # unsigned ("Sign to Run Locally"); used by CI
#
# Output: dist/safari-app/Toddle Tweaks.app and dist/toddle-tweaks-safari-<version>.zip
# List your certificates' SHA-1s with:  security find-identity -v -p codesigning
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TEAM="${TT_TEAM_ID:-}"
IDENTITY=""
ADHOC=0
BUNDLE_ID="${TT_BUNDLE_ID:-app.toddletweaks.safari}"
while [ $# -gt 0 ]; do
  case "$1" in
    --team) TEAM="$2"; shift 2 ;;
    --adhoc) ADHOC=1; shift ;;
    --identity) IDENTITY="$2"; shift 2 ;;
    --bundle-id) BUNDLE_ID="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done
# --identity: build unsigned like CI, then sign the result with that certificate.
[ -n "$IDENTITY" ] && ADHOC=1
if [ "$ADHOC" = 0 ] && [ -z "$TEAM" ]; then
  echo "Pass --identity <SHA-1>, --team <TEAMID> (or set TT_TEAM_ID), or --adhoc for an unsigned build." >&2
  exit 2
fi

VERSION=$(node -p "require('$ROOT/manifest.json').version")
# Build number that always grows with the version: 2.7.1 → 20701.
BUILD=$(node -p "'$VERSION'.split('.').reduce((n, p) => n * 100 + +p, 0)")

node "$ROOT/scripts/build.mjs"

PROJ="$ROOT/dist/safari-xcode"
OUT="$ROOT/dist/safari-app"
rm -rf "$PROJ" "$OUT"
xcrun safari-web-extension-converter "$ROOT/dist/safari" \
  --project-location "$PROJ" \
  --app-name "Toddle Tweaks" \
  --bundle-identifier "$BUNDLE_ID" \
  --macos-only --swift --copy-resources \
  --no-open --no-prompt --force

XCODEPROJ=$(find "$PROJ" -maxdepth 3 -name '*.xcodeproj' | head -1)
[ -n "$XCODEPROJ" ] || { echo "Converter produced no Xcode project" >&2; exit 1; }

# The converter doesn't always derive the extension's ID from --bundle-identifier, and Xcode
# refuses to embed an extension whose ID isn't "<app id>.<something>". Set both explicitly.
PBX="$XCODEPROJ/project.pbxproj"
grep -n 'PRODUCT_BUNDLE_IDENTIFIER' "$PBX" | sort -u
perl -pi -e 's/PRODUCT_BUNDLE_IDENTIFIER = "?[^;"]*Extension"?;/PRODUCT_BUNDLE_IDENTIFIER = "'"$BUNDLE_ID"'.Extension";/; s/PRODUCT_BUNDLE_IDENTIFIER = "?(?![^;"]*Extension)[^;"]*"?;/PRODUCT_BUNDLE_IDENTIFIER = "'"$BUNDLE_ID"'";/' "$PBX"
# The container app asks Safari about its extension by ID.
grep -rl 'extensionBundleIdentifier' "$PROJ" --include='*.swift' | while read -r f; do
  perl -pi -e 's/(let extensionBundleIdentifier = )"[^"]*"/$1"'"$BUNDLE_ID"'.Extension"/' "$f"
done
grep -n 'PRODUCT_BUNDLE_IDENTIFIER' "$PBX" | sort -u

ARGS=(-project "$XCODEPROJ" -scheme "Toddle Tweaks" -configuration Release
      -derivedDataPath "$PROJ/build"
      MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD"
      MACOSX_DEPLOYMENT_TARGET="${TT_MACOS_MIN:-13.0}")
if [ "$ADHOC" = 1 ]; then
  ARGS+=(CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER=)
else
  ARGS+=(CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$TEAM" -allowProvisioningUpdates)
fi
LOG="$PROJ/xcodebuild.log"
if ! xcodebuild "${ARGS[@]}" build > "$LOG" 2>&1; then
  grep -E 'error|BUILD FAILED' "$LOG" | tail -30 >&2
  echo "xcodebuild failed; full log: $LOG" >&2
  exit 1
fi

APP="$PROJ/build/Build/Products/Release/Toddle Tweaks.app"
[ -d "$APP" ] || { echo "No app at $APP" >&2; exit 1; }
mkdir -p "$OUT"
ditto "$APP" "$OUT/Toddle Tweaks.app"
# Xcode registered its build product with macOS. Drop it so Safari can't pick that copy
# (unsigned in --identity mode) over the one you install.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$APP" >/dev/null 2>&1 || true
rm -rf "$APP"

if [ -n "$IDENTITY" ]; then
  # Inside out: the extension first, then the app. Keep the entitlements (sandbox) Xcode gave each.
  for code in "$OUT/Toddle Tweaks.app"/Contents/PlugIns/*.appex "$OUT/Toddle Tweaks.app"; do
    codesign --force --sign "$IDENTITY" --timestamp=none \
      --options runtime --preserve-metadata=identifier,entitlements "$code"
  done
  codesign --verify --deep --strict "$OUT/Toddle Tweaks.app"
  echo "Signed with: $(codesign -dvv "$OUT/Toddle Tweaks.app" 2>&1 | sed -n 's/^Authority=//p' | head -1)"
fi

ZIP="$ROOT/dist/toddle-tweaks-safari-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$OUT/Toddle Tweaks.app" "$ZIP"

SHORT=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$OUT/Toddle Tweaks.app/Contents/Info.plist")
echo "✔ safari: dist/safari-app/Toddle Tweaks.app ($SHORT) and ${ZIP#"$ROOT/"}"
