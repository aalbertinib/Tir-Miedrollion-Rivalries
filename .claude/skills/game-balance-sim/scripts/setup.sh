#!/bin/bash
# setup.sh <sim-dir>: throwaway copy of the repo with the balance tunables, ready for run.sh
set -e
SIM=${1:?sim dir}; GODOT=${GODOT:?set GODOT to a Godot 4.7 executable}
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(cd "$HERE/../../../.." && pwd)
rm -rf "$SIM"; mkdir -p "$SIM"
cp -r "$ROOT/assets" "$ROOT/scripts" "$ROOT/project.godot" "$ROOT/main.tscn" "$ROOT"/icon.* "$SIM"/ 2>/dev/null || true
(cd "$SIM" && patch -p1 < "$HERE/game.gd.diff" && patch -p1 < "$HERE/ai.gd.diff")
cp "$HERE/sim.gd" "$SIM/sim.gd"
"$GODOT" --headless --path "$SIM" --import >/dev/null 2>&1 || true
echo "ready: $SIM"
