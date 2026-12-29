#!/bin/bash
# Builds build/Dropshift.app (menu-bar only). Ad-hoc signed by default; Developer ID + notarized in CI.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="Dropshift"
APP="build/${APP_NAME}.app"
NOTARIZE=false
INSTALL_DIR=""

usage() {
  cat <<USAGE
Usage: $0 [options]

  --notarize       Notarize and staple the app bundle (needs a Developer ID SIGN_IDENTITY)
  --install        Install to /Applications
  --install-user   Install to ~/Applications
  -h, --help       Show this help

Environment:
  VERSION          CFBundleShortVersionString/CFBundleVersion (default: Info.plist's value)
  SIGN_IDENTITY    codesign identity (default "-" = ad-hoc)
  NOTARY_PROFILE   notarytool keychain profile (default "converto-notary")
  NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER
                   App Store Connect API key; used instead of NOTARY_PROFILE when set
USAGE
}

while [ $# -gt 0 ]; do
  case "$1" in
    --notarize)     NOTARIZE=true ;;
    --install)      INSTALL_DIR="/Applications" ;;
    --install-user) INSTALL_DIR="${HOME}/Applications" ;;
    -h|--help)      usage; exit 0 ;;
    *)              echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
  shift
done

swift build -c release
BIN="$(swift build -c release --show-bin-path)/${APP_NAME}"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/${APP_NAME}"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

if [ -n "${VERSION:-}" ]; then
  /usr/libexec/PlistBuddy \
    -c "Set :CFBundleShortVersionString ${VERSION}" \
    -c "Set :CFBundleVersion ${VERSION}" \
    "$APP/Contents/Info.plist"
fi

# "-" = ad-hoc (local dev); a "Developer ID Application: ..." identity for distribution
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
if [ "${NOTARIZE}" = true ] && [ "${SIGN_IDENTITY}" = "-" ]; then
  echo "--notarize requires SIGN_IDENTITY to be a Developer ID Application identity" >&2
  exit 1
fi

echo "Signing (${SIGN_IDENTITY})..."
if [ "${SIGN_IDENTITY}" = "-" ]; then
  codesign --force --sign - "$APP"
else
  # Hardened runtime + secure timestamp are required for notarization
  codesign --force --options runtime --timestamp --sign "${SIGN_IDENTITY}" "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"

if [ "${NOTARIZE}" = true ]; then
  echo "Notarizing..."
  # CI authenticates with an App Store Connect API key; locally, a stored keychain profile
  if [ -n "${NOTARY_KEY_PATH:-}" ]; then
    NOTARY_AUTH=(--key "${NOTARY_KEY_PATH}" --key-id "${NOTARY_KEY_ID}" --issuer "${NOTARY_ISSUER}")
  else
    NOTARY_AUTH=(--keychain-profile "${NOTARY_PROFILE:-converto-notary}")
  fi
  ditto -c -k --keepParent "$APP" "build/${APP_NAME}-notarize.zip"
  xcrun notarytool submit "build/${APP_NAME}-notarize.zip" "${NOTARY_AUTH[@]}" --wait
  rm -f "build/${APP_NAME}-notarize.zip"
  xcrun stapler staple "$APP"
  spctl --assess --type execute --verbose=4 "$APP"
fi

if [ -n "${INSTALL_DIR}" ]; then
  echo "Installing to ${INSTALL_DIR}..."
  mkdir -p "${INSTALL_DIR}"
  if pgrep -x "${APP_NAME}" >/dev/null; then
    osascript -e "tell application \"${APP_NAME}\" to quit" 2>/dev/null || killall "${APP_NAME}" 2>/dev/null || true
  fi
  rm -rf "${INSTALL_DIR}/${APP_NAME}.app"
  cp -R "$APP" "${INSTALL_DIR}/"
  APP="${INSTALL_DIR}/${APP_NAME}.app"
fi

# Locally: register with Launch Services and refresh the Services menu so the Finder
# right-click actions show up without logging out. Not needed on CI runners.
if [ -z "${CI:-}" ]; then
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
  /System/Library/CoreServices/pbs -update
fi

echo "Built $APP"
