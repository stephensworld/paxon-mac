#!/bin/sh
# Baut aus build/Paxon.app ein Xcode-Archiv (Paxon.xcarchive) und lädt es auf
# Wunsch über Xcodes automatische Signatur zu App Store Connect hoch.
# Inoffizielle macOS-Portierung von Paxon (MIT-Lizenz, siehe LICENSE.md).
#
# PAXON_TEAM_ID:       Team-ID (Pflicht)
# PAXON_SIGN_IDENTITY: Entwicklungszertifikat (Name oder SHA-1); Xcode signiert
#                      beim Export mit dem verwalteten Distributionszertifikat neu
# PAXON_ARCHIVE_DIR:   Ausgabeordner (Vorgabe build/archive)
# PAXON_UPLOAD=1:      nach dem Archivieren mit xcodebuild -exportArchive
#                      hochladen (braucht einen in Xcode angemeldeten Account)
# Übrige Variablen (PAXON_BUNDLE_ID, PAXON_VERSION, PAXON_BUILD) wie bei
# make-app.sh, das mit PAXON_SANDBOX=1 aufgerufen wird.
cd "$(dirname "$0")" || exit 1
[ -n "$PAXON_TEAM_ID" ] || { echo "PAXON_TEAM_ID fehlt" >&2; exit 1; }
[ -n "$PAXON_SIGN_IDENTITY" ] || { echo "PAXON_SIGN_IDENTITY fehlt" >&2; exit 1; }
BUNDLE_ID="${PAXON_BUNDLE_ID:-de.stwo.paxon}"
OUT="${PAXON_ARCHIVE_DIR:-build/archive}"

# Bündel mit Sandbox bauen (ad hoc), danach mit Team-Kennungen neu signieren
PAXON_SANDBOX=1 PAXON_SIGN_IDENTITY=- ./make-app.sh >/dev/null || exit 1
APP=build/Paxon.app
ENT=build/Paxon-archive.entitlements
cp Paxon.entitlements "$ENT"
/usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $PAXON_TEAM_ID.$BUNDLE_ID" \
  -c "Add :com.apple.developer.team-identifier string $PAXON_TEAM_ID" "$ENT" >/dev/null || exit 1
/usr/bin/codesign --force --options runtime --timestamp=none --entitlements "$ENT" \
  --sign "$PAXON_SIGN_IDENTITY" "$APP" || exit 1
SIGNER=$(/usr/bin/codesign -dvv "$APP" 2>&1 | awk -F= '/^Authority=/{print $2; exit}')

PLIST="$APP/Contents/Info.plist"
SHORTVER=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")
BUILDNR=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST")
ARCHS=$(/usr/bin/lipo -archs "$APP/Contents/MacOS/Paxon")

ARCHIVE="$OUT/Paxon.xcarchive"
rm -rf "$ARCHIVE"
mkdir -p "$ARCHIVE/Products/Applications" "$ARCHIVE/dSYMs" || exit 1
/usr/bin/ditto "$APP" "$ARCHIVE/Products/Applications/Paxon.app" || exit 1
ARCHXML=""
for A in $ARCHS; do ARCHXML="$ARCHXML<string>$A</string>"; done
cat > "$ARCHIVE/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>ApplicationProperties</key>
  <dict>
    <key>ApplicationPath</key><string>Applications/Paxon.app</string>
    <key>Architectures</key><array>$ARCHXML</array>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleShortVersionString</key><string>$SHORTVER</string>
    <key>CFBundleVersion</key><string>$BUILDNR</string>
    <key>SigningIdentity</key><string>$SIGNER</string>
    <key>Team</key><string>$PAXON_TEAM_ID</string>
  </dict>
  <key>ArchiveVersion</key><integer>2</integer>
  <key>CreationDate</key><date>$(date -u +%Y-%m-%dT%H:%M:%SZ)</date>
  <key>Name</key><string>Paxon</string>
  <key>SchemeName</key><string>Paxon</string>
</dict>
</plist>
PLIST

# Exportoptionen: Xcode 15.3 und neuer kennen "app-store-connect"
XCMAJOR=$(xcodebuild -version | awk '/^Xcode /{split($2, v, "."); print v[1] * 100 + v[2]; exit}')
METHOD=app-store-connect
[ "$XCMAJOR" -lt 1503 ] && METHOD=app-store
cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>$METHOD</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>$PAXON_TEAM_ID</string>
  <key>signingStyle</key><string>automatic</string>
  <key>uploadSymbols</key><false/>
</dict>
</plist>
PLIST
echo "$ARCHIVE ($SHORTVER, Build $BUILDNR)"

if [ -n "$PAXON_UPLOAD" ]; then
  rm -rf "$OUT/export"
  xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$OUT/ExportOptions.plist" \
    -exportPath "$OUT/export" -allowProvisioningUpdates </dev/null || exit 1
fi
