#!/usr/bin/env bash
set -euo pipefail

notify_user() {
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "Process Recovery" "$1" "$2" 2>/dev/null || true
    fi
}

start_time() {
    local stat
    [[ -r "/proc/$1/stat" ]] || return 1
    stat=$(<"/proc/$1/stat")
    stat=${stat##*) }
    set -- $stat
    printf '%s\n' "${20}"
}

is_protected() {
    case "$1" in
        systemd|systemd-*|init|kthreadd|kworker/*|migration/*|rcu*|watchdog*|\
        sway|swaybar|swaybg|swayidle|swaylock|waybar|Xwayland|\
        dbus-daemon|dbus-broker|pipewire|pipewire-pulse|wireplumber|\
        polkitd|NetworkManager|wpa_supplicant|bluetoothd|\
        gnome-keyring-*|xdg-desktop-portal*|\
        login|greetd|sshd|agetty|systemd-logind|systemd-oomd|\
        bash|zsh|fish|sh|foot|alacritty|kitty|tmux|screen|\
        kill-top-memory-process.sh)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

candidate=""
while read -r pid rss comm; do
    [[ "$pid" =~ ^[0-9]+$ && "$rss" =~ ^[0-9]+$ ]] || continue
    ((pid == $$ || pid == PPID)) && continue
    is_protected "$comm" && continue
    candidate="$pid $rss $comm"
    break
done < <(ps -eo pid=,rss=,comm= --sort=-rss)

if [[ -z "$candidate" ]]; then
    notify_user "Memory recovery" "No eligible user process was found."
    exit 0
fi

read -r pid rss comm <<< "$candidate"
if [[ "${1:-}" == "--dry-run" ]]; then
    printf 'Would stop %s (PID %s, about %s MiB RSS)\n' "$comm" "$pid" "$((rss / 1024))"
    exit 0
fi

initial_start=$(start_time "$pid") || {
    notify_user "Memory recovery" "The selected process already exited."
    exit 0
}
memory_mb=$((rss / 1024))

kill -TERM "$pid" 2>/dev/null || {
    notify_user "Memory recovery" "Could not stop $comm (PID $pid)."
    exit 1
}

for _ in {1..4}; do
    [[ ! -e "/proc/$pid" ]] && break
    sleep 1
done

if [[ -e "/proc/$pid" ]] && [[ "$(start_time "$pid" 2>/dev/null || true)" == "$initial_start" ]]; then
    kill -KILL "$pid" 2>/dev/null || true
fi

notify_user "Memory recovery" "Stopped $comm (PID $pid, about ${memory_mb} MiB RSS)."
