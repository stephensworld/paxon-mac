#!/bin/sh
# Baut build/Paxon.pkg für den Mac App Store bzw. TestFlight (lädt nichts hoch).
# Inoffizielle macOS-Portierung von Paxon (MIT-Lizenz, siehe LICENSE.md).
#
# Pflicht:
#   PAXON_SIGN_IDENTITY       "Apple Distribution: …" (Zertifikat für das Programm)
#   PAXON_INSTALLER_IDENTITY  "3rd Party Mac Developer Installer: …" bzw.
#                             "Mac Installer Distribution: …" (Zertifikat für das Paket)
#   PAXON_PROFILE             Bereitstellungsprofil (Mac App Store) für die Bündelkennung
# Optional:
#   PAXON_BUNDLE_ID           Bündelkennung wie in App Store Connect (Vorgabe de.stwo.paxon)
#   PAXON_TEAM_ID             Team-ID (Vorgabe: aus dem Profil)
#   PAXON_BUILD               Buildnummer, bei jedem Upload erhöhen
# Weitere Argumente gehen an build.sh.
cd "$(dirname "$0")" || exit 1
fail() { echo "make-pkg.sh: $*" >&2; exit 1; }
[ -n "$PAXON_SIGN_IDENTITY" ] || fail "PAXON_SIGN_IDENTITY fehlt (Apple Distribution: …)"
[ "$PAXON_SIGN_IDENTITY" != "-" ] || fail "Ad-hoc-Signatur ist für den Store nicht möglich"
[ -n "$PAXON_INSTALLER_IDENTITY" ] || fail "PAXON_INSTALLER_IDENTITY fehlt (Installer-Zertifikat)"
[ -n "$PAXON_PROFILE" ] || fail "PAXON_PROFILE fehlt (.provisionprofile für den Mac App Store)"
[ -f "$PAXON_PROFILE" ] || fail "Profil nicht gefunden: $PAXON_PROFILE"
PAXON_BUNDLE_ID="${PAXON_BUNDLE_ID:-de.stwo.paxon}"; export PAXON_BUNDLE_ID
/usr/bin/security find-identity -v -p codesigning | grep -qF "$PAXON_SIGN_IDENTITY" ||
  fail "Signaturidentität nicht im Schlüsselbund: $PAXON_SIGN_IDENTITY"
/usr/bin/security find-identity -v | grep -qF "$PAXON_INSTALLER_IDENTITY" ||
  fail "Installer-Identität nicht im Schlüsselbund: $PAXON_INSTALLER_IDENTITY"

PAXON_SANDBOX=1 ./make-app.sh "$@" || fail "make-app.sh fehlgeschlagen"
APP=build/Paxon.app
/usr/bin/codesign --verify --strict "$APP" || fail "Signatur des Bündels ungültig"

rm -f build/Paxon.pkg
/usr/bin/productbuild --component "$APP" /Applications --sign "$PAXON_INSTALLER_IDENTITY" build/Paxon.pkg ||
  fail "productbuild fehlgeschlagen"

SHORT=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")
echo "mac/build/Paxon.pkg"
echo
echo "Hochladen (nicht ausgeführt; <App-ID> = Apple ID der App aus App Store Connect,"
echo "API-Schlüssel unter ~/.appstoreconnect/private_keys/AuthKey_<Schlüssel-ID>.p8):"
echo "  xcrun altool --upload-package mac/build/Paxon.pkg --type macos --apple-id <App-ID> \\"
echo "    --bundle-id $PAXON_BUNDLE_ID --bundle-version $BUILD --bundle-short-version-string $SHORT \\"
echo "    --apiKey <Schlüssel-ID> --apiIssuer <Aussteller-ID>"
