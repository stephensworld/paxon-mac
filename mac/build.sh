#!/bin/sh
# Baut Paxon für macOS (Free Pascal 3.2.2 + Lazarus/LCL Cocoa).
# LAZARUSDIR zeigt auf einen Lazarus-Quellbaum mit gebautem lazbuild.
LAZARUSDIR="${LAZARUSDIR:-$HOME/Library/Caches/paxon-toolchain/lazarus}"
cd "$(dirname "$0")" || exit 1
mkdir -p build/lib
exec "$LAZARUSDIR/lazbuild" --lazarusdir="$LAZARUSDIR" --pcp="$LAZARUSDIR/../config" --ws=cocoa "$@" Paxon.lpi
