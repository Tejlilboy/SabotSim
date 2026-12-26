#!/bin/bash
# Runs every test, at most 10 at once. From Git Bash: bash tests/run_all.sh
cd "$(dirname "$0")/.."
G="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Programs/Godot/Godot_v4.8-stable_win64_console.exe}"
D="$(mktemp -d)"
"$G" --headless --path . --import > "$D/import.txt" 2>&1
grep -q ERROR "$D/import.txt" && { cat "$D/import.txt"; exit 1; }
job() { local n="$1" t=$SECONDS; shift; timeout 200 "$G" --headless --fixed-fps 120 --path . -s "$@" > "$D/$n.log" 2>&1; echo "exit $?" >> "$D/$n.log"; echo "$((SECONDS - t)) s  $n" >> "$D/times.txt"; }
gate() { while [ "$(jobs -rp | wc -l)" -ge 10 ]; do wait -n; done; }
for f in real arcade; do for p in 0 1 2 3; do gate; job "gait_${f}_$p" tests/test_gait.gd -- $f $p & done; done
for f in real arcade; do gate; job "terrain_$f" tests/test_terrain.gd -- $f & done
for i in 0 1 2 3 4 5 6 7 8 9 10 11; do gate; job "yard_$i" tests/test_yard.gd -- $i & done
for i in 0 1 2 3 4; do gate; job "physics_$i" tests/test_physics.gd -- $i & done
for i in 0 1 2 3 4; do gate; job "zones_$i" tests/test_zones.gd -- $i & done
for i in 0 1 2 3 4 5; do gate; job "places_$i" tests/test_places.gd -- $i & done
for i in 0 1 2 3; do gate; job "build_$i" tests/test_build.gd -- $i & done
gate; job aim tests/test_aim.gd &
gate; job gun tests/test_gun.gd &
gate; job rig tests/test_rig.gd &
for i in 0 1 2 3; do gate; job "arm_$i" tests/test_arm.gd -- $i & done
for i in 0 1 2; do gate; job "menu_$i" tests/test_menu.gd -- $i & done
for i in 0 1 2; do gate; job "hud_$i" tests/test_hud.gd -- $i & done
# the game started the normal way, not from a test script
gate; (timeout 100 "$G" --headless --path . --quit-after 400 > "$D/start.log" 2>&1; echo "exit $?" >> "$D/start.log") &
for i in 0 1 2 3 4; do gate; job "battle_$i" tests/test_battle.gd -- $i & done
wait
bad=0
for x in "$D"/*.log; do
	if [ "$(tail -1 "$x")" = "exit 0" ] && ! grep ERROR "$x" | grep -qv "resources still in use at exit"; then echo "pass  $(basename "$x" .log)"
	else bad=1; echo "FAIL  $(basename "$x" .log)"; grep -E 'ERROR|\{ "|at: |^exit' "$x" | sort | uniq -c | head -12; fi
done
echo "slowest: $(sort -rn "$D/times.txt" | head -5 | tr "\n" ",")"
echo "logs: $D"
exit $bad
