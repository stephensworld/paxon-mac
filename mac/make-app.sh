#!/bin/sh
# Baut build/Paxon.app: Programm, Info.plist, Symbol und Lizenztexte.
# Inoffizielle macOS-Portierung von Paxon (MIT-Lizenz, siehe LICENSE.md).
cd "$(dirname "$0")" || exit 1
./build.sh "$@" || exit 1
VERSION="${PAXON_VERSION:-3.1.3012}"
# PAXON_SIGN_IDENTITY: Zertifikat für die Signatur (Vorgabe "-": ad hoc)
# PAXON_SANDBOX=1:     mit App-Sandbox signieren (Paxon.entitlements)
# PAXON_BUNDLE_ID:     Bündelkennung
# PAXON_VERSION:       Versionsnummer (CFBundleShortVersionString, Vorgabe 3.1.3012)
# PAXON_BUILD:         Buildnummer (CFBundleVersion, Vorgabe: VERSION)
# PAXON_PROFILE:       Bereitstellungsprofil (.provisionprofile), wird als
#                      Contents/embedded.provisionprofile eingebettet (nur mit PAXON_SANDBOX=1)
# PAXON_TEAM_ID:       Team-ID für die Entitlements bei PAXON_PROFILE
#                      (Vorgabe: aus dem Profil gelesen)
SIGN_IDENTITY="${PAXON_SIGN_IDENTITY:--}"
BUNDLE_ID="${PAXON_BUNDLE_ID:-de.stwo.paxon}"
BUILD="${PAXON_BUILD:-$VERSION}"
case "$BUILD" in
  ''|*[!0-9.]*) echo "PAXON_BUILD muss eine Zahl sein (z. B. 3012 oder 3.1.3012)" >&2; exit 1;;
esac
ENTITLEMENTS=Paxon.entitlements
if [ -n "$PAXON_PROFILE" ]; then
  [ -n "$PAXON_SANDBOX" ] || { echo "PAXON_PROFILE nur zusammen mit PAXON_SANDBOX=1" >&2; exit 1; }
  [ -f "$PAXON_PROFILE" ] || { echo "Profil nicht gefunden: $PAXON_PROFILE" >&2; exit 1; }
  TEAM_ID="$PAXON_TEAM_ID"
  if [ -z "$TEAM_ID" ]; then
    mkdir -p build
    /usr/bin/security cms -D -i "$PAXON_PROFILE" > build/profile.plist 2>/dev/null &&
      TEAM_ID=$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' build/profile.plist 2>/dev/null)
  fi
  [ -n "$TEAM_ID" ] || { echo "PAXON_TEAM_ID fehlt (und ist nicht aus dem Profil lesbar)" >&2; exit 1; }
  # Entitlements für den Store: eingecheckte Datei plus Kennungen, nur unter build/
  mkdir -p build
  ENTITLEMENTS=build/Paxon-store.entitlements
  cp Paxon.entitlements "$ENTITLEMENTS"
  /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM_ID.$BUNDLE_ID" \
    -c "Add :com.apple.developer.team-identifier string $TEAM_ID" "$ENTITLEMENTS" >/dev/null || exit 1
fi
APP=build/Paxon.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/Paxon "$APP/Contents/MacOS/Paxon"
/usr/bin/strip "$APP/Contents/MacOS/Paxon"

# SDK- und Xcode-Angaben zur Bauzeit (für LC_BUILD_VERSION und Info.plist)
MINOS=12.0
SDKVER=$(xcrun --sdk macosx --show-sdk-version 2>/dev/null)
SDKBUILD=$(xcrun --sdk macosx --show-sdk-build-version 2>/dev/null)
PLATVER=$(xcrun --sdk macosx --show-sdk-platform-version 2>/dev/null)
XCVER=$(xcodebuild -version 2>/dev/null | awk '/^Xcode /{print $2; exit}')
XCBUILD=$(xcodebuild -version 2>/dev/null | awk '/^Build version /{print $3; exit}')
OSBUILD=$(sw_vers -buildVersion)
[ -n "$SDKVER" ] && [ -n "$SDKBUILD" ] && [ -n "$XCVER" ] && [ -n "$XCBUILD" ] ||
  { echo "make-app.sh: Xcode/SDK nicht ermittelbar (xcode-select auf Xcode.app setzen)" >&2; exit 1; }
[ -n "$PLATVER" ] || PLATVER=$SDKVER
# DTXcode wie Xcode: 16.2 -> 1620, 16.2.1 -> 1621
DTXCODE=$(echo "$XCVER" | awk -F. '{printf "%02d%d%d", $1, $2, $3}')
# Falls der Linker Mindest- oder SDK-Version nicht gesetzt hat: nachträglich eintragen
BV=$(/usr/bin/vtool -show-build "$APP/Contents/MacOS/Paxon")
if ! echo "$BV" | grep -Eq "^ *sdk $SDKVER\$" || ! echo "$BV" | grep -Eq "^ *minos $MINOS\$"; then
  /usr/bin/vtool -set-build-version macos "$MINOS" "$SDKVER" -replace \
    -output "$APP/Contents/MacOS/Paxon.tmp" "$APP/Contents/MacOS/Paxon" || exit 1
  mv "$APP/Contents/MacOS/Paxon.tmp" "$APP/Contents/MacOS/Paxon"
fi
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
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>CFBundleIconFile</key><string>Paxon</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>ITSAppUsesNonExemptEncryption</key><false/>
  <key>LSMinimumSystemVersion</key><string>$MINOS</string>
  <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
  <key>DTCompiler</key><string>com.apple.compilers.llvm.clang.1_0</string>
  <key>DTPlatformName</key><string>macosx</string>
  <key>DTPlatformVersion</key><string>$PLATVER</string>
  <key>DTPlatformBuild</key><string>$SDKBUILD</string>
  <key>DTSDKName</key><string>macosx$SDKVER</string>
  <key>DTSDKBuild</key><string>$SDKBUILD</string>
  <key>DTXcode</key><string>$DTXCODE</string>
  <key>DTXcodeBuild</key><string>$XCBUILD</string>
  <key>BuildMachineOSBuild</key><string>$OSBUILD</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSQuitAlwaysKeepsWindows</key><false/>
  <key>NSHumanReadableCopyright</key><string>Copyright 1996-2026 Ulf Haueisen. Inoffizielle macOS-Portierung. MIT-Lizenz.</string>
</dict>
</plist>
PLIST
[ -n "$PAXON_PROFILE" ] && cp "$PAXON_PROFILE" "$APP/Contents/embedded.provisionprofile"
if [ -n "$PAXON_SANDBOX" ]; then
  /usr/bin/codesign --force --options runtime --timestamp=none --entitlements "$ENTITLEMENTS" --sign "$SIGN_IDENTITY" "$APP" || exit 1
elif [ "$SIGN_IDENTITY" = "-" ]; then
  /usr/bin/codesign --force --sign - "$APP" >/dev/null 2>&1
else
  /usr/bin/codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP" || exit 1
fi
echo "$APP"
