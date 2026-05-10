#!/usr/bin/env bash
# Solução do exercício 2.3 — drain processa no máximo N teclas por tick.

set -u
TICK=0.1
MAX_KEYS_PER_TICK=3

cleanup() { stty "$STTY_BACKUP"; printf '\033[?25h'; }
STTY_BACKUP=$(stty -g)
trap cleanup EXIT INT TERM
stty -echo -icanon min 0 time 0
printf '\033[?25l\033[2J\033[H'

read_input_capped() {
    local k count=0
    while (( count < MAX_KEYS_PER_TICK )) && read -rsn1 -t 0.001 k; do
        echo "  - tecla: $k" >&2
        count=$((count+1))
    done
    echo "$count"
}

i=0
while true; do
    printf '\033[1;1H\033[Ktick %d (cole texto pra testar; q sai)' "$i"
    n=$(read_input_capped 2>&3) 3>&1
    printf '\033[2;1H\033[Kprocessadas neste tick: %s' "$n"
    i=$((i+1))

    # Verificação de saída — uma única tecla extra
    read -rsn1 -t 0.001 k && [[ "$k" == "q" ]] && exit 0

    sleep "$TICK"
done
