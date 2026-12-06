#!/usr/bin/env bash
# Runs one round of exploratory playtests (tools/playtest/playtest.gd): four headless runs
# at once with different setups, then one run in a real window that takes screenshots for
# judging how things look. Each run writes report.json, summary.md and events.log (and the
# windowed one PNGs) to its own folder under <out root>/round<N>/.
#
#   tools/playtest/batch.sh <out root> [round] [seconds]
#
# Rounds rotate the floors, weapons and settings so later rounds cover new ground. Seconds
# (default 120) is how long each run plays; the round takes about that long plus loading,
# since the headless runs go in parallel and the windowed one runs alongside them.
# Write the output outside the repo. Needs GODOT set, as for tools/check.sh.
set -uo pipefail
cd "$(dirname "$0")/../.."

GODOT="${GODOT:-godot}"
OUT="${1:?usage: tools/playtest/batch.sh <out root> [round] [seconds]}"
ROUND="${2:-1}"
SECONDS_EACH="${3:-120}"
DIR="$OUT/round$ROUND"
mkdir -p "$DIR"

# Floors 1..6 and the four weapons, shifted each round.
f() { echo $(( ( ($1 + ROUND - 1) % 6 ) + 1 )); }
w() { echo $(( ($1 + ROUND - 1) % 4 )); }

# run <name> <headless|window> <bot options...>
run() {
	local name="$1" mode="$2"; shift 2
	local flags=()
	[ "$mode" = headless ] && flags=(--headless)
	# A run that hangs (an infinite loop, a deadlock) is killed after a minute's grace.
	# perf=0: the runs share the CPU, so their frame times say nothing about the game.
	timeout $(( SECONDS_EACH + 60 )) "$GODOT" "${flags[@]}" --path . -s res://tools/playtest/playtest.gd -- \
		out="$DIR/$name" seconds="$SECONDS_EACH" seed="$ROUND$RANDOM" perf=0 "$@" >"$DIR/$name.log" 2>&1
	echo "$name exited $?"
}

# Explorer: walks the floor room by room the way a player would.
run explore headless floor="$(f 0)" secondary="$(w 0)" chaos=0.1 &
# Sightseer: jumps between rooms to see as many layouts and enemies as it can, unkillable.
run sightsee headless floor="$(f 2)" secondary="$(w 1)" god=1 teleport=12 coins=300 &
# Brawler: mashes, rolls and uses items a lot; the boss door is likely.
run brawl headless floor="$(f 4)" secondary="$(w 2)" chaos=0.5 coins=300 boss=0.5 &
# Mortal: the real timer runs, so it dies and goes through game over and new runs.
run mortal headless floor="$(f 1)" secondary="$(w 3)" freeze_timer=0 chaos=0.2 &
# Watcher: a real window, for screenshots of moments and every 15 s.
run watch window floor="$(f 3)" secondary="$(w 1)" teleport=25 coins=200 shots=15 moments=2 &
wait

echo
for summary in "$DIR"/*/summary.md; do
	echo "== $summary"
done
grep -L "PLAYTEST DONE" "$DIR"/*.log | sed 's/^/NO REPORT (crashed or hung?): /'
