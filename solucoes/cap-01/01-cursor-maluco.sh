#!/usr/bin/env bash
# Solução do exercício 1.1 — desenha * em posição aleatória
# até o usuário apertar 'q'.

set -u

STTY_BACKUP=$(stty -g)
trap 'stty "$STTY_BACKUP"; printf "\033[?25h\033[2J\033[H"' EXIT
stty -echo -icanon
printf '\033[?25l\033[2J'

LINES=$(tput lines)
COLS=$(tput cols)

while true; do
    read -rsn1 k
    [[ "$k" == "q" ]] && break
    row=$(( RANDOM % LINES + 1 ))
    col=$(( RANDOM % COLS + 1 ))
    printf '\033[%d;%dH*' "$row" "$col"
done
