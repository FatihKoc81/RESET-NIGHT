#!/usr/bin/env bash
# Ön koşul olarak Godot 4.6.3 ve Linux'ta timeout kullanılır.
set -euo pipefail
cd "$(dirname "$0")"/../godot
engine="${GODOT:-godot}"
logs="$(mktemp -d)"
export RN_TEST=1 XDG_DATA_HOME="$logs/profile"
mkdir -p "$XDG_DATA_HOME"
echo "Test günlükleri $logs altında."
if [[ "${1:-}" == "" ]]; then
    "$engine" --headless --import >"$logs/import.log" 2>&1 || { tail -n 40 "$logs/import.log"; exit 1; }
    for task in scenes harbor; do
        timeout 180 "$engine" --headless --script "res://scripts/validate_$task.gd" >"$logs/$task.log" 2>&1 || { cat "$logs/$task.log"; exit 1; }
        cat "$logs/$task.log"
        if grep -q 'ERROR:' "$logs/$task.log"; then exit 1; fi
    done
    set -- 2 3 4
fi
run_peer() {
    export XDG_DATA_HOME="$logs/$count-$1"
    mkdir -p "$XDG_DATA_HOME"
    timeout 150 "$engine" --headless --script res://scripts/validate_coop.gd -- "$1" "$count" "$port" >"$logs/$count-$1.log" 2>&1
}
for count in "$@"; do
    [[ "$count" =~ ^[2-4]$ ]] || exit 2
    port=$(( 2460 + count ))
    run_peer host &
    pids=($!)
    for i in {1..200}; do
        grep -q 'HOST READY' "$logs/$count-host.log" 2>/dev/null && break
        if ! kill -0 "${pids[0]}" 2>/dev/null; then cat "$logs/$count-host.log"; exit 1; fi
        sleep .25
    done
    for ((i=1;i<count;i++)); do
        run_peer "client$i" &
        pids+=($!)
    done
    failed=0
    for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
    for file in "$logs/$count-"*.log; do
        cat "$file"
        grep -q 'COOP PASS' "$file" || failed=1
        if grep -q 'ERROR:' "$file"; then failed=1; fi
    done
    if [[ "$failed" == "1" ]]; then exit 1; fi
done
