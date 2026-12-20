#!/bin/bash
# run.sh <name> <design> <n> [tune-json]: n games split over JOBS processes -> $OUT/<name>.jsonl
SIM=${SIM:?set SIM to the dir made by setup.sh}; GODOT=${GODOT:?set GODOT}; OUT=${OUT:-$SIM/res}; JOBS=${JOBS:-4}
mkdir -p "$OUT"; name=$1; d=$2; n=$3; tune=${4:-"{}"}; q=$((n/JOBS))
for k in $(seq 0 $((JOBS-1))); do
  "$GODOT" --headless --path "$SIM" --script res://sim.gd -- --design=$d --n=$q --start=$((k*q+1)) "--tune=$tune" --out="$OUT/$name.$k.jsonl" >/dev/null 2>&1 &
done; wait
cat "$OUT"/$name.[0-9]*.jsonl > "$OUT/$name.jsonl"; rm "$OUT"/$name.[0-9]*.jsonl
echo "$name $(wc -l < "$OUT/$name.jsonl")"
