#!/usr/bin/env bash
# Foge-do-Ponto: jogo de terminal.
# Jogador (#) foge do perseguidor (o) por 60 segundos numa arena 40x20.

set -u

W=40
H=20
TICK=0.05
ENEMY_COOLDOWN=2   # inimigo move a cada N ticks
DURATION=60

px=5; py=10
ex=35; ey=10
start_secs=0
last_dir=""
result=""
STTY_BACKUP=""
tick_count=0

cleanup() {
    [[ -n "$STTY_BACKUP" ]] && stty "$STTY_BACKUP" 2>/dev/null
    printf '\033[?25h\033[0m'
    printf '\033[%d;1H' $((H+5))
    [[ -n "$result" ]] && echo "$result"
}

STTY_BACKUP=$(stty -g)
trap cleanup EXIT
trap 'result="Interrompido."; exit 130' INT TERM

stty -echo -icanon
printf '\033[?25l\033[2J\033[H'

# goto row col (0-indexed, mesma convenção do tput cup original)
goto() { printf '\033[%d;%dH' $(($1+1)) $(($2+1)); }

draw_arena() {
    local i r border
    border='+'
    for ((i=0;i<W;i++)); do border+='-'; done
    border+='+'
    goto 0 0; printf '%s' "$border"
    for ((r=1;r<=H;r++)); do
        goto $r 0;        printf '|'
        goto $r $((W+1)); printf '|'
    done
    goto $((H+1)) 0; printf '%s' "$border"
}

# put_cell x y char  (x,y são coordenadas internas da arena, 0-indexed)
put_cell() { printf '\033[%d;%dH%s' $(($2 + 2)) $(($1 + 2)) "$3"; }

read_input() {
    local k
    last_dir=""
    while read -rsn1 -t 0.001 k; do
        case "$k" in
            w|W) last_dir=U;;
            s|S) last_dir=D;;
            a|A) last_dir=L;;
            d|D) last_dir=R;;
            q|Q) result="Saiu do jogo."; exit 0;;
        esac
    done
    return 0
}

move_player() {
    local nx=$px ny=$py
    case "$last_dir" in
        U) ny=$((py-1));;
        D) ny=$((py+1));;
        L) nx=$((px-1));;
        R) nx=$((px+1));;
        *) return;;
    esac
    if (( nx >= 0 && nx < W && ny >= 0 && ny < H )); then
        put_cell $px $py ' '
        px=$nx; py=$ny
    fi
}

move_enemy() {
    local dx=$((px - ex))
    local dy=$((py - ey))
    local adx=${dx#-}
    local ady=${dy#-}
    local sx=0 sy=0
    (( dx > 0 )) && sx=1
    (( dx < 0 )) && sx=-1
    (( dy > 0 )) && sy=1
    (( dy < 0 )) && sy=-1
    local nx=$ex ny=$ey
    if (( adx >= ady )); then
        nx=$((ex + sx))
    else
        ny=$((ey + sy))
    fi
    if (( nx >= 0 && nx < W && ny >= 0 && ny < H )); then
        put_cell $ex $ey ' '
        ex=$nx; ey=$ny
    fi
}

render_hud() {
    local elapsed=$(( SECONDS - start_secs ))
    local remaining=$(( DURATION - elapsed ))
    (( remaining < 0 )) && remaining=0
    goto $((H+2)) 0
    printf 'Tempo: %2ds  |  WASD: mover  |  Q: sair          ' "$remaining"
}

end_lose() {
    put_cell $px $py 'X'
    result="Voce foi pego em $(( SECONDS - start_secs ))s. Tente de novo!"
    sleep 0.4
    exit 0
}

draw_arena
put_cell $px $py '#'
put_cell $ex $ey 'o'
goto $((H+3)) 0
printf 'Pressione qualquer tecla para comecar...'
read -rsn1 _

stty min 0 time 0
goto $((H+3)) 0
printf '                                               '
start_secs=$SECONDS

while true; do
    read_input
    move_player
    (( px == ex && py == ey )) && end_lose

    if (( tick_count % ENEMY_COOLDOWN == 0 )); then
        move_enemy
        (( px == ex && py == ey )) && end_lose
    fi

    put_cell $px $py '#'
    put_cell $ex $ey 'o'
    render_hud

    if (( SECONDS - start_secs >= DURATION )); then
        result="Vitoria! Voce sobreviveu ${DURATION}s."
        sleep 0.5
        exit 0
    fi

    tick_count=$((tick_count + 1))
    sleep $TICK
done
