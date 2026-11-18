#!/usr/bin/env bash
set -euo pipefail

notify_user() {
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "Process Recovery" "$1" "$2" 2>/dev/null || true
    fi
}

flutter_pids() {
    ps -eo pid=,comm=,args= | awk '
        $2 == "flutter" ||
        ($2 ~ /^dart/ && $0 ~ /flutter_(tools|test)\.snapshot/) ||
        $2 == "flutter_tester" ||
        ($2 == "bash" && $0 ~ /\/flutter([[:space:]]|$)/) {
            print $1
        }
    '
}

mapfile -t pids < <(flutter_pids)
if ((${#pids[@]} == 0)); then
    notify_user "Flutter" "No Flutter process is running."
    exit 0
fi

if [[ "${1:-}" == "--dry-run" ]]; then
    printf 'Would stop Flutter PID(s): %s\n' "${pids[*]}"
    exit 0
fi

for pid in "${pids[@]}"; do
    kill -TERM "$pid" 2>/dev/null || true
done

sleep 2
mapfile -t remaining < <(flutter_pids)
for pid in "${remaining[@]}"; do
    kill -KILL "$pid" 2>/dev/null || true
done

notify_user "Flutter stopped" "Stopped ${#pids[@]} Flutter process(es)."
