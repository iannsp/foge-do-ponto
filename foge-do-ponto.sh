#!/usr/bin/env bash
# Foge-do-Ponto: jogo de terminal com ilhas.
# Jogador (#) foge do perseguidor (o), que usa BFS para contornar ilhas (@).

set -u

W=40
H=20
TICK=0.03
ENEMY_COOLDOWN=4
DURATION=60
N_ISLANDS_MIN=4
N_ISLANDS_MAX=6

px=5; py=10
ex=35; ey=10
declare -a BLOCK
start_secs=0
last_dir=""
result=""
last_beep_sec=-1
STTY_BACKUP=""
tick_count=0
bfs_dx=0
bfs_dy=0
SLEEP_FIFO=""

cleanup() {
    [[ -n "$STTY_BACKUP" ]] && stty "$STTY_BACKUP" 2>/dev/null
    printf '\033[?25h\033[0m'
    printf '\033[%d;1H' $((H+5))
    exec 7>&- 2>/dev/null
    [[ -n "$SLEEP_FIFO" && -e "$SLEEP_FIFO" ]] && rm -f "$SLEEP_FIFO"
    [[ -n "$result" ]] && echo "$result"
}

STTY_BACKUP=$(stty -g)
trap cleanup EXIT
trap 'result="Interrompido."; exit 130' INT TERM

stty -echo -icanon
printf '\033[?25l\033[2J\033[H'

goto() { printf '\033[%d;%dH' $(($1+1)) $(($2+1)); }
put_cell() { printf '\033[%d;%dH%s' $(($2 + 2)) $(($1 + 2)) "$3"; }
is_block() { local i=$(($2 * W + $1)); [[ -n "${BLOCK[$i]+x}" ]]; }

place_islands() {
    BLOCK=()
    local target=$((N_ISLANDS_MIN + RANDOM % (N_ISLANDS_MAX - N_ISLANDS_MIN + 1)))
    local placed=0 attempts=0
    while (( placed < target && attempts < 300 )); do
        attempts=$((attempts+1))
        local shape=$((RANDOM % 4))
        local sw sh
        case $shape in
            0) sw=1; sh=1;;
            1) sw=2; sh=1;;
            2) sw=1; sh=2;;
            3) sw=2; sh=2;;
        esac
        local ox=$((1 + RANDOM % (W - sw - 1)))
        local oy=$((1 + RANDOM % (H - sh - 1)))

        local conflict=0
        local dx dy
        for ((dy=-1; dy<=sh; dy++)); do
            for ((dx=-1; dx<=sw; dx++)); do
                local cx=$((ox+dx)) cy=$((oy+dy))
                (( cx < 0 || cx >= W || cy < 0 || cy >= H )) && continue
                if (( (cx == px && cy == py) || (cx == ex && cy == ey) )); then
                    conflict=1; break 2
                fi
                local i=$((cy * W + cx))
                if [[ -n "${BLOCK[$i]+x}" ]]; then
                    conflict=1; break 2
                fi
            done
        done

        if (( conflict == 0 )); then
            for ((dy=0; dy<sh; dy++)); do
                for ((dx=0; dx<sw; dx++)); do
                    local i=$(((oy+dy) * W + (ox+dx)))
                    BLOCK[$i]=1
                done
            done
            placed=$((placed+1))
        fi
    done
}

reachable() {
    local sx=$1 sy=$2 tx=$3 ty=$4
    local sidx=$((sy * W + sx))
    local tidx=$((ty * W + tx))
    local -a visited=()
    local -a queue=($sidx)
    visited[$sidx]=1
    local head=0
    while (( head < ${#queue[@]} )); do
        local cidx=${queue[$head]}
        head=$((head+1))
        (( cidx == tidx )) && return 0
        local cx=$((cidx % W)) cy=$((cidx / W))
        local nidx
        if (( cy > 0 )); then
            nidx=$((cidx - W))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; queue+=($nidx)
            fi
        fi
        if (( cy < H-1 )); then
            nidx=$((cidx + W))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; queue+=($nidx)
            fi
        fi
        if (( cx > 0 )); then
            nidx=$((cidx - 1))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; queue+=($nidx)
            fi
        fi
        if (( cx < W-1 )); then
            nidx=$((cidx + 1))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; queue+=($nidx)
            fi
        fi
    done
    return 1
}

gen_arena() {
    local tries=0
    while (( tries < 20 )); do
        place_islands
        if reachable $ex $ey $px $py; then return 0; fi
        tries=$((tries+1))
    done
    BLOCK=()
}

bfs_next_step() {
    local sx=$1 sy=$2 tx=$3 ty=$4
    local sidx=$((sy * W + sx))
    local tidx=$((ty * W + tx))
    local -a visited=()
    local -a parent=()
    local -a queue=($sidx)
    visited[$sidx]=1
    local head=0 found=0
    while (( head < ${#queue[@]} )); do
        local cidx=${queue[$head]}
        head=$((head+1))
        if (( cidx == tidx )); then
            found=1; break
        fi
        local cx=$((cidx % W)) cy=$((cidx / W))
        local nidx
        if (( cy > 0 )); then
            nidx=$((cidx - W))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; parent[$nidx]=$cidx; queue+=($nidx)
            fi
        fi
        if (( cy < H-1 )); then
            nidx=$((cidx + W))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; parent[$nidx]=$cidx; queue+=($nidx)
            fi
        fi
        if (( cx > 0 )); then
            nidx=$((cidx - 1))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; parent[$nidx]=$cidx; queue+=($nidx)
            fi
        fi
        if (( cx < W-1 )); then
            nidx=$((cidx + 1))
            if [[ -z "${visited[$nidx]+x}" && -z "${BLOCK[$nidx]+x}" ]]; then
                visited[$nidx]=1; parent[$nidx]=$cidx; queue+=($nidx)
            fi
        fi
    done
    if (( found == 0 )); then
        bfs_dx=0; bfs_dy=0; return
    fi
    local cur=$tidx prev=$tidx
    while (( cur != sidx )); do
        prev=$cur
        cur=${parent[$cur]}
    done
    bfs_dx=$(((prev % W) - sx))
    bfs_dy=$(((prev / W) - sy))
}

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

draw_islands() {
    local x y i
    for ((y=0;y<H;y++)); do
        for ((x=0;x<W;x++)); do
            i=$((y * W + x))
            [[ -n "${BLOCK[$i]+x}" ]] && put_cell $x $y '@'
        done
    done
}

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
    (( nx < 0 || nx >= W || ny < 0 || ny >= H )) && return
    is_block $nx $ny && return
    put_cell $px $py ' '
    px=$nx; py=$ny
}

move_enemy() {
    bfs_next_step $ex $ey $px $py
    (( bfs_dx == 0 && bfs_dy == 0 )) && return
    local nx=$((ex + bfs_dx))
    local ny=$((ey + bfs_dy))
    put_cell $ex $ey ' '
    ex=$nx; ey=$ny
}

render_hud() {
    local elapsed=$(( SECONDS - start_secs ))
    local remaining=$(( DURATION - elapsed ))
    (( remaining < 0 )) && remaining=0
    local color='\033[0m'
    (( remaining <= 10 )) && color='\033[33m'
    (( remaining <= 5 )) && color='\033[31m'
    goto $((H+2)) 0
    printf '%bTempo: %2ds\033[0m  |  WASD: mover  |  Q: sair          ' "$color" "$remaining"
}

beep_if_milestone() {
    local elapsed=$(( SECONDS - start_secs ))
    local remaining=$(( DURATION - elapsed ))
    if (( remaining == 5 || remaining == 0 )) && (( remaining != last_beep_sec )); then
        printf '\a'
        last_beep_sec=$remaining
    fi
}

enemy_glyph() {
    local dx=$((px - ex)) dy=$((py - ey))
    local adx=${dx#-} ady=${dy#-}
    if (( adx + ady <= 2 )); then
        printf 'O'
    else
        printf 'o'
    fi
}

end_lose() {
    local i
    for ((i=0; i<3; i++)); do
        put_cell $px $py 'X'
        sleep 0.08
        put_cell $px $py ' '
        sleep 0.08
    done
    put_cell $px $py 'X'
    result="Voce foi pego em $(( SECONDS - start_secs ))s. Tente de novo!"
    sleep 0.3
    exit 0
}

gen_arena
draw_arena
draw_islands
put_cell $px $py '#'
put_cell $ex $ey 'o'
goto $((H+3)) 0
printf 'Pressione qualquer tecla para comecar...'
read -rsn1 _

stty min 0 time 0
goto $((H+3)) 0
printf '                                               '

SLEEP_FIFO=$(mktemp -u "${TMPDIR:-/tmp}/foge.XXXXXX")
mkfifo "$SLEEP_FIFO"
exec 7<> "$SLEEP_FIFO"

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
    put_cell $ex $ey "$(enemy_glyph)"
    render_hud
    beep_if_milestone

    if (( SECONDS - start_secs >= DURATION )); then
        result="Vitoria! Voce sobreviveu ${DURATION}s."
        sleep 0.5
        exit 0
    fi

    tick_count=$((tick_count + 1))
    read -t $TICK -u 7 _ 2>/dev/null || true
done
