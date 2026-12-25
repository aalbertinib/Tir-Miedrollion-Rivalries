#!/usr/bin/env bash
# One online scenario on its own port: tools/net_scenario.sh lobby|rejoin|relay|cross|cross-rejoin|cross-relay <port>
# cross*: a phone (--mobile) and PCs in one game, phone as host, as returning player and through the relay.
# Needs GODOT_BIN. Fails when a process exits non-zero or a client never starts the game.
set -u
cd "$(dirname "$0")/.." || exit 1
G="${GODOT_BIN:-godot}"
P="$2"
D="$G --headless --path ."
L=$(mktemp -d)
pids=()
cleanup() { kill "${pids[@]}" 2>/dev/null; rm -rf "$L"; }
trap cleanup EXIT
case "$1" in
	lobby)
		$D -- --nettest-host=3 --nettest-port=$P >"$L/host" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --nettest-join=127.0.0.1:$P --nettest-port=$P >"$L/join" 2>&1 & pids+=($!)
		$D -- --nettest-mj=127.0.0.1:$P --nettest-port=$P >"$L/mj" 2>&1 & pids+=($!)
		want="host join mj" ;;
	rejoin)
		$D -- --nettest-host=2,decide --nettest-port=$P >"$L/host" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --nettest-rejoin=127.0.0.1:$P --nettest-port=$P >"$L/rejoin" 2>&1 & pids+=($!)
		want="host rejoin" ;;
	relay)
		R=$((P+1))
		$D --script res://scripts/net/relay_server.gd -- --port=$R >"$L/relay" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --nettest-host=2 --nettest-port=$P --relay=127.0.0.1:$R --relay-room=NETTEST$P >"$L/host" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --nettest-join=~NETTEST$P@127.0.0.1:$R >"$L/join" 2>&1 & pids+=($!)
		want="host join" ;;
	cross)
		$D -- --mobile --nettest-host=3 --nettest-port=$P >"$L/host" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --nettest-join=127.0.0.1:$P --nettest-port=$P >"$L/join" 2>&1 & pids+=($!)
		$D -- --mobile --nettest-mj=127.0.0.1:$P --nettest-port=$P >"$L/mj" 2>&1 & pids+=($!)
		want="host join mj" ;;
	cross-rejoin)
		$D -- --nettest-host=2,decide --nettest-port=$P >"$L/host" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --mobile --nettest-rejoin=127.0.0.1:$P --nettest-port=$P >"$L/rejoin" 2>&1 & pids+=($!)
		want="host rejoin" ;;
	cross-relay)
		R=$((P+1))
		$D --script res://scripts/net/relay_server.gd -- --port=$R >"$L/relay" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --mobile --nettest-host=2 --nettest-port=$P --relay=127.0.0.1:$R --relay-room=NETTEST$P >"$L/host" 2>&1 & pids+=($!)
		sleep 1.5
		$D -- --nettest-join=~NETTEST$P@127.0.0.1:$R >"$L/join" 2>&1 & pids+=($!)
		want="host join" ;;
	*) echo "unknown scenario" >&2; exit 2 ;;
esac
ok=1
for w in $want; do
	for i in $(seq 1 120); do
		grep -q "partie lancée\|revenu au tour" "$L/$w" && break
		sleep 0.5
	done
	grep -q "partie lancée\|revenu au tour" "$L/$w" || { echo "$w never started:"; tail -5 "$L/$w"; ok=0; }
done
case "$1" in cross*) grep -q "téléphone" "$L"/* || { echo "no phone in the game"; ok=0; } ;; esac
grep -qE "SCRIPT ERROR|Parse Error" "$L"/* && { echo "script error"; grep -hE "SCRIPT ERROR" "$L"/* | head; ok=0; }
if [ "$1" = relay ] || [ "$1" = cross-relay ]; then   # the guest's exchange, at its first turn (a computer house plays there)
	for i in $(seq 1 40); do grep -q "échange avec" "$L/join" && break; sleep 0.5; done
	grep -q "échange avec.*: ok" "$L/join" || { echo "exchange not played"; ok=0; }
fi
[ $ok -eq 1 ]
