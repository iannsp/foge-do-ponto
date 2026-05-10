#!/usr/bin/env bash
# Solução do exercício 1.2 — cleanup com cursor antes do stty,
# pra que o cursor volte mesmo se stty falhar.

set -u

cleanup() {
    printf '\033[?25h\033[0m'           # 1) cursor visível, atributos limpos
    stty "$STTY_BACKUP" 2>/dev/null     # 2) restaura modo de terminal (silencia erro)
    printf '\033[2J\033[H'              # 3) limpa tela e move cursor pro topo
}

STTY_BACKUP=$(stty -g)
trap cleanup EXIT INT TERM

stty -echo -icanon
printf '\033[?25l\033[2J'

printf '\033[10;20HEm modo raw. Aperte qualquer tecla pra sair...'
read -rsn1 _

# Note: kill -9 PID NÃO dispara o trap.
# SIGKILL é tratado pelo kernel; processo é encerrado sem chance de cleanup.
# Se você precisa lidar com isso, considere wrapper externo (systemd, supervisor)
# que detecte exit anormal e rode cleanup separado.
