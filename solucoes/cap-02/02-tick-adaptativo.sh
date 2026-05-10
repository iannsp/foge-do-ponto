#!/usr/bin/env bash
# Solução do exercício 2.2 — tick adaptativo:
# sleep = TICK - elapsed (no mínimo 0).

set -u
TICK=0.05

cleanup() { stty "$STTY_BACKUP"; printf '\033[?25h'; }
STTY_BACKUP=$(stty -g)
trap cleanup EXIT INT TERM
stty -echo -icanon min 0 time 0
printf '\033[?25l\033[2J\033[H'

simulate_work() {
    # Simula carga variável dentro do tick (ms aleatórios)
    local fake_ms=$((RANDOM % 80))
    local sleep_for
    sleep_for=$(awk -v ms="$fake_ms" 'BEGIN{print ms/1000}')
    sleep "$sleep_for"
    echo "$fake_ms"
}

i=0
while true; do
    t0=$EPOCHREALTIME
    work_ms=$(simulate_work)
    t1=$EPOCHREALTIME
    elapsed=$(awk -v a="$t0" -v b="$t1" 'BEGIN{print b-a}')
    sleep_for=$(awk -v t="$TICK" -v e="$elapsed" 'BEGIN{print (t > e) ? t - e : 0}')

    printf '\033[1;1H\033[Ktick %d: trabalho %sms, dormiu %ss (q sai)' \
           "$i" "$work_ms" "$sleep_for"
    i=$((i+1))

    sleep "$sleep_for"

    # Verifica saída
    read -rsn1 -t 0.001 k && [[ "$k" == "q" ]] && exit 0
done
