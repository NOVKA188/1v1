#!/bin/bash
# Runs the tests much faster: every file on its own, and as many at once as this PC has
# cores.
#
#     tools/test.sh
#     tools/test.sh gun_tests bot_tests
#
# Set GODOT if you start Godot by another name, and AT_ONCE for another number of cores.
set -uo pipefail
cd "$(dirname "$0")/.."

if [ ! -d .godot ]; then
	echo "Godot has not looked at the project yet. Run tools/set_up.sh first."
	exit 1
fi
godot=${GODOT:-godot}
suites=("$@")
if [ $# = 0 ]; then
	mapfile -t suites < <(basename -s .gd -a tests/*_tests.gd | grep -v '^run_tests$')
fi
said=$(mktemp -d)
trap 'rm -r "$said"' EXIT

# Each gets a folder of its own for what the game saves. Windows has another name for that.
run() {
	XDG_DATA_HOME=$said/$1 APPDATA=$said/$1 timeout 900 "$godot" --headless --fixed-fps 120 -s tests/run_tests.gd -- "$1" \
		> "$said/$1.txt" 2>&1 || touch "$said/failed"
}

for suite in "${suites[@]}"; do
	while [ "$(jobs -rp | wc -l)" -ge "${AT_ONCE:-$(nproc)}" ]; do
		wait -n
	done
	run "$suite" &
done
wait

for suite in "${suites[@]}"; do
	if grep -q 'checks in' "$said/$suite.txt"; then
		echo "$suite: $(sed -n '/checks in/,$p' "$said/$suite.txt" | grep -E 'checks in|^  [a-z]')"
	else
		echo "$suite did not finish:"
		tail -n 20 "$said/$suite.txt"
	fi
done
[ ! -e "$said/failed" ]
