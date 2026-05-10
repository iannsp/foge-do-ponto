#!/usr/bin/env bash
# Solução do exercício 1.3 — detecta seta vs tecla comum.
# Setas mandam 3 bytes: \033 [ A/B/C/D

set -u
STTY_BACKUP=$(stty -g)
trap 'stty "$STTY_BACKUP"' EXIT
stty -echo -icanon

echo "Aperte teclas (Ctrl+C pra sair)..."
while true; do
    read -rsn1 k
    if [[ "$k" == $'\033' ]]; then
        # Lê mais 2 bytes com timeout curto.
        # Se timeout, era ESC puro. Se chegou, é sequência.
        read -rsn1 -t 0.01 k2 || { echo "ESC sozinho"; continue; }
        read -rsn1 -t 0.01 k3 || { echo "ESC + $k2 (incompleto)"; continue; }
        if [[ "$k2" == "[" ]]; then
            case "$k3" in
                A) echo "SETA: cima" ;;
                B) echo "SETA: baixo" ;;
                C) echo "SETA: direita" ;;
                D) echo "SETA: esquerda" ;;
                *) echo "Sequência desconhecida: ESC[$k3" ;;
            esac
        else
            echo "ESC + $k2$k3"
        fi
    else
        echo "OUTRA: '$k'"
    fi
done
