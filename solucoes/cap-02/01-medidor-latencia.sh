#!/usr/bin/env bash
# Solução do exercício 2.1 — mede latência entre keypress e processamento.

set -u
TICK=0.05

cleanup() { stty "$STTY_BACKUP"; printf '\033[?25h\033[0m'; }
STTY_BACKUP=$(stty -g)
trap cleanup EXIT INT TERM

stty -echo -icanon min 0 time 0
printf '\033[?25l\033[2J\033[H'

last_key_time=""

read_input() {
    local k
    while read -rsn1 -t 0.001 k; do
        if [[ "$k" == "q" ]]; then exit 0; fi
        last_key_time="$EPOCHREALTIME"
    done
}

render() {
    if [[ -n "$last_key_time" ]]; then
        local now="$EPOCHREALTIME"
        local elapsed_ms
        elapsed_ms=$(awk -v a="$last_key_time" -v b="$now" 'BEGIN{printf "%.1f", (b-a)*1000}')
        printf '\033[1;1H\033[KLat: %s ms (q sai)' "$elapsed_ms"
        last_key_time=""
    fi
}

while true; do
    read_input
    render
    sleep "$TICK"
done
