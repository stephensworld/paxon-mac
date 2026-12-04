#!/bin/sh
# Baut Paxon für macOS (Free Pascal 3.2.2 + Lazarus/LCL Cocoa).
# LAZARUSDIR zeigt auf einen Lazarus-Quellbaum mit gebautem lazbuild.
LAZARUSDIR="${LAZARUSDIR:-$HOME/Library/Caches/paxon-toolchain/lazarus}"
cd "$(dirname "$0")" || exit 1
mkdir -p build/lib
# Mindestversion 12.0 (App Store Connect verlangt sie für reine arm64-Programme);
# als SDK-Version trägt der Linker die des installierten Xcode ein
# (LC_BUILD_VERSION), wie es App Store Connect verlangt. Gelinkt wird weiter
# gegen das SDK, das FPC wählt (ld_classic liest neuere .tbd nicht).
MINOS=12.0
SDKVER=$(xcrun --sdk macosx --show-sdk-version 2>/dev/null)
if [ -n "$SDKVER" ]; then
  set -- "--opt=-k-platform_version -kmacos -k$MINOS -k$SDKVER" "$@"
else
  echo "build.sh: Warnung: xcrun liefert keine SDK-Version, LC_BUILD_VERSION bleibt unverändert" >&2
fi
exec "$LAZARUSDIR/lazbuild" --lazarusdir="$LAZARUSDIR" --pcp="$LAZARUSDIR/../config" --ws=cocoa "$@" Paxon.lpi
