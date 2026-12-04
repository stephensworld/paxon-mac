#!/bin/sh
# Baut build/Paxon.app: Programm, Info.plist, Symbol und Lizenztexte.
# Inoffizielle macOS-Portierung von Paxon (MIT-Lizenz, siehe LICENSE.md).
cd "$(dirname "$0")" || exit 1
./build.sh "$@" || exit 1
VERSION=3.1.3012
# PAXON_SIGN_IDENTITY: Zertifikat für die Signatur (Vorgabe "-": ad hoc)
# PAXON_SANDBOX=1:     mit App-Sandbox signieren (Paxon.entitlements)
# PAXON_BUNDLE_ID:     Bündelkennung
SIGN_IDENTITY="${PAXON_SIGN_IDENTITY:--}"
BUNDLE_ID="${PAXON_BUNDLE_ID:-app.paxon.mac.unofficial}"
APP=build/Paxon.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/Paxon "$APP/Contents/MacOS/Paxon"
/usr/bin/strip "$APP/Contents/MacOS/Paxon"
printf 'APPL????' > "$APP/Contents/PkgInfo"
cp ../LICENSE.md "$APP/Contents/Resources/LICENSE.md"
cp ../src/VCL/tbxthemes/LICENSE "$APP/Contents/Resources/LICENSE-TBX.txt"
cp -R ../src/Sound "$APP/Contents/Resources/Sound"

# Symbol: icon/Paxon-1024.png (aus icon/Paxon.svg: rsvg-convert -w 1024) in den Größen von macOS
ICONSET=build/Paxon.iconset
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
for S in 16 32 128 256 512; do
  sips -z $S $S icon/Paxon-1024.png --out "$ICONSET/icon_${S}x${S}.png" >/dev/null
  D=$((S * 2))
  sips -z $D $D icon/Paxon-1024.png --out "$ICONSET/icon_${S}x${S}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Paxon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>de</string>
  <key>CFBundleExecutable</key><string>Paxon</string>
  <key>CFBundleName</key><string>Paxon</string>
  <key>CFBundleDisplayName</key><string>Paxon</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleSignature</key><string>????</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundleIconFile</key><string>Paxon</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>ITSAppUsesNonExemptEncryption</key><false/>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSQuitAlwaysKeepsWindows</key><false/>
  <key>NSHumanReadableCopyright</key><string>Copyright 1996-2026 Ulf Haueisen. Inoffizielle macOS-Portierung. MIT-Lizenz.</string>
</dict>
</plist>
PLIST
if [ -n "$PAXON_SANDBOX" ]; then
  /usr/bin/codesign --force --options runtime --timestamp=none --entitlements Paxon.entitlements --sign "$SIGN_IDENTITY" "$APP" || exit 1
elif [ "$SIGN_IDENTITY" = "-" ]; then
  /usr/bin/codesign --force --sign - "$APP" >/dev/null 2>&1
else
  /usr/bin/codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP" || exit 1
fi
echo "$APP"
