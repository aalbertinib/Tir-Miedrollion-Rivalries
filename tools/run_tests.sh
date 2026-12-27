#!/usr/bin/env bash
# Parallel test runner: one Godot process per mode, each with its own user data dir.
# Usage: GODOT=<exe> tools/run_tests.sh [quick|full|net|<mode>...] [-j N]
#   quick (default): headless modes + windowed UI tests, no screenshots
#   full: quick + --shot* captures + net scenarios
# A mode running longer than TEST_TIMEOUT s (default 600) fails. Imports the project first.
# Logs: .test_logs/<mode>.log. Exit 1 if any mode fails.
set -u
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
JOBS="$(nproc 2>/dev/null || echo 2)"
SEL=()
while [ $# -gt 0 ]; do
	case "$1" in
		-j) JOBS="$2"; shift 2 ;;
		*) SEL+=("$1"); shift ;;
	esac
done
[ ${#SEL[@]} -eq 0 ] && SEL=(quick)

# Longest first: the run lasts as long as its slowest mode, so those must start first.
HEADLESS=(lifetest savetest autotest tutotest watchtest paneltest unpacktest langtest ruletest cfgtest texts)
WINDOWED=(phone-touch followtest clicktest tiptest animtest toasttest edgetest stilltest monkeytest routetest zonetest phone-drag turnlocktest focustest dragtest)
NET=(net-lobby net-rejoin net-relay net-cross net-cross-rejoin net-cross-relay)
SHOTS=(shot-sizes-0 shot-sizes-1 shot-sizes-2 shot-sizes-3 shot shot-catalog shot-look shot-march shot-tuto phone-shot phone-small phone-tuto phone-play)

MODES=()
for s in "${SEL[@]}"; do
	case "$s" in
		quick) MODES+=("${WINDOWED[@]}" "${HEADLESS[@]}") ;;
		full) MODES+=("${SHOTS[@]}" "${WINDOWED[@]}" "${NET[@]}" "${HEADLESS[@]}") ;;
		net) MODES+=("${NET[@]}") ;;
		# release: the picture modes on several games; a failure names its seed (rerun: mode@seed)
		seeds) for sd in ${SEEDS:-3 7 19 42}; do for pm in shot-sizes-0 shot-sizes-1 shot-sizes-2 shot-sizes-3 shot phone-shot phone-small; do MODES+=("$pm@$sd"); done; done ;;
		*) MODES+=("$s") ;;
	esac
done

OUT=.test_logs
rm -rf "$OUT"; mkdir -p "$OUT"
export GODOT_BIN="$GODOT" TEST_TIMEOUT="${TEST_TIMEOUT:-600}"

run_one() {
	m="$1"; SEEDARG=""; b="$m"
	case "$m" in *@*) b="${m%@*}"; SEEDARG="--game-seed=${m##*@}" ;; esac
	d="$PWD/$OUT/home_$m"; mkdir -p "$d"
	export XDG_DATA_HOME="$d" XDG_CONFIG_HOME="$d" XDG_CACHE_HOME="$d"
	s=$(date +%s.%N)
	case "$b" in
		autotest|tutotest|lifetest|paneltest|savetest|unpacktest|cfgtest|watchtest|ruletest|langtest) timeout "$TEST_TIMEOUT" "$GODOT_BIN" --headless --path . -- "--$m" ;;
		texts) python3 -I tools/extract_texts.py --check ;;
		net-lobby) bash tools/net_scenario.sh lobby 24680 ;;
		net-rejoin) bash tools/net_scenario.sh rejoin 24690 ;;
		net-relay) bash tools/net_scenario.sh relay 24700 ;;
		net-cross) bash tools/net_scenario.sh cross 24710 ;;
		net-cross-rejoin) bash tools/net_scenario.sh cross-rejoin 24720 ;;
		net-cross-relay) bash tools/net_scenario.sh cross-relay 24730 ;;
		# fixed frame length: the paces compared do not depend on the machine's load
		followtest) timeout "$TEST_TIMEOUT" xvfb-run -a "$GODOT_BIN" --fixed-fps 20 --path . -- --norender "--$m" ;;
		monkeytest) timeout "$TEST_TIMEOUT" xvfb-run -a "$GODOT_BIN" --fixed-fps 20 --path . -- "--$m" ;;
		# a 2400 × 1080 phone at 400 dpi, played on a computer (Platform: --mobile); the shots add a notch and a gesture bar
		phone-touch) timeout "$TEST_TIMEOUT" xvfb-run -a -s "-screen 0 2400x1080x24" "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . --resolution 2400x1080 -- --mobile --dpi=400 --cutout=110,0,0,60 --norender --touchtest ;;
		phone-drag) timeout "$TEST_TIMEOUT" xvfb-run -a -s "-screen 0 2400x1080x24" "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . --resolution 2400x1080 -- --mobile --dpi=400 --cutout=110,0,0,60 --norender --dragtest ;;
		phone-shot) timeout "$TEST_TIMEOUT" xvfb-run -a -s "-screen 0 2400x1080x24" "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . --resolution 2400x1080 -- --mobile --dpi=400 --cutout=110,0,0,40 --camera=20,484,74,74 --norender --shot $SEEDARG ;;
		phone-small) timeout "$TEST_TIMEOUT" xvfb-run -a -s "-screen 0 1966x881x24" "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . --resolution 1966x881 -- --mobile --dpi=400 --cutout=90,0,0,40 --camera=16,410,60,60 --ui=1.0 --norender --shot $SEEDARG ;;
		phone-tuto) timeout "$TEST_TIMEOUT" xvfb-run -a -s "-screen 0 1966x881x24" "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . --resolution 1966x881 -- --mobile --dpi=400 --cutout=90,0,0,40 --ui=1.0 --norender --shot-tuto $SEEDARG ;;
		phone-play) timeout "$TEST_TIMEOUT" xvfb-run -a -s "-screen 0 2400x1080x24" "$GODOT_BIN" --fixed-fps 20 --path . --resolution 2400x1080 -- --mobile --dpi=400 --cutout=110,0,0,40 --norender --playtest --turns=5 $SEEDARG ;;
		# nothing drawn between pictures (--norender; dev.grab draws on demand); frames last 1/20 s of game time
		clicktest|tiptest|stilltest|turnlocktest|focustest|dragtest|zonetest|edgetest|toasttest|routetest) timeout "$TEST_TIMEOUT" xvfb-run -a "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . -- --norender "--$m" ;;
		# the 4 window sizes of shot-sizes side by side
		shot-sizes-[0-3]) timeout "$TEST_TIMEOUT" xvfb-run -a "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . -- --norender --shot-sizes "--size=${b##*-}" $SEEDARG ;;
		shot|shot-catalog|shot-look|shot-march|shot-tuto|shot-sizes) timeout "$TEST_TIMEOUT" xvfb-run -a "$GODOT_BIN" --fixed-fps ${FPS:-20} --path . -- --norender "--$b" $SEEDARG ;;
		*) timeout "$TEST_TIMEOUT" xvfb-run -a "$GODOT_BIN" --path . -- "--$b" ;;
	esac >"$OUT/$m.log" 2>&1
	rc=$?
	if [ $rc -eq 0 ] && grep -qE "SCRIPT ERROR|Parse Error" "$OUT/$m.log"; then rc=1; fi
	# an engine error would open the error window at a player's (Main._exit_tree tells)
	if [ $rc -eq 0 ] && grep -q "^ERREUR DU MOTEUR" "$OUT/$m.log"; then rc=1; fi
	if [ $rc -eq 0 ] && grep -q "ÉCRASÉ:" "$OUT/$m.log"; then rc=1; fi
	e=$(date +%s.%N)
	printf "%-12s %s %6.1fs\n" "$m" "$([ $rc -eq 0 ] && echo ok || echo FAIL)" "$(echo "$e - $s" | bc)"
	[ $rc -eq 0 ]
}
export -f run_one
export OUT

START=$(date +%s)
"$GODOT" --headless --path . --import >"$OUT/import.log" 2>&1
# a script that does not parse fails every mode: stop now
if grep -qE "SCRIPT ERROR|Parse Error" "$OUT/import.log"; then grep -E "SCRIPT ERROR|Parse Error" -A2 "$OUT/import.log" | head -20; echo "script error at import, nothing run"; exit 1; fi
RUN=()
for m in "${MODES[@]}"; do
	case "$m" in
		net-*|shot*|phone-*|texts|*@*) RUN+=("$m") ;;
		*) if grep -qs -- "\"--$m\"" scripts/dev/dev_modes.gd scripts/app/main.gd; then RUN+=("$m"); else echo "$m skipped (not in this tree)"; fi ;;
	esac
done
printf "%s\n" "${RUN[@]}" | xargs -P "$JOBS" -I{} bash -c 'run_one {}' | tee "$OUT/summary.txt"
FAILS=$(grep -c FAIL "$OUT/summary.txt")
echo "total $(( $(date +%s) - START ))s, ${FAILS} failed (jobs $JOBS, logs in $OUT/)"
rm -rf "$OUT"/home_*
[ "$FAILS" -eq 0 ]
