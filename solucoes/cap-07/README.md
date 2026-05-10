# Soluções — Capítulo 7: Performance, o primeiro grande puzzle

## 7.1 Mede tu mesmo

```bash
total_us=0
tick_count_perf=0

while true; do
    t0=$EPOCHREALTIME
    # ... tick ...
    t1=$EPOCHREALTIME
    delta_us=$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%d", (b-a)*1000000}')
    total_us=$((total_us + delta_us))
    tick_count_perf=$((tick_count_perf + 1))

    if (( tick_count_perf >= 100 )); then
        avg_us=$((total_us / tick_count_perf))
        printf '\033[%d;30HAvg: %d us' $((H+2)) "$avg_us"
        total_us=0; tick_count_perf=0
    fi
done
```

**Bate com a previsão (~12 ms de overhead com `tput`)?** Geralmente sim, com erro de 20-30%. A própria medida tem overhead (`awk` forka). Pra reduzir, mede a cada 100 ticks em vez de a cada tick.

## 7.2 Profile por fase

```bash
t0=$EPOCHREALTIME
read_input
t1=$EPOCHREALTIME
move_player; move_enemy
t2=$EPOCHREALTIME
render
t3=$EPOCHREALTIME
sleep_for_tick
t4=$EPOCHREALTIME

# Acumule deltas em três variáveis, divida por N a cada 100 ticks
```

**Onde está o tempo:**
- `read_input` é dominado pelo timeout do `read -t 0.001` (~1 ms por iteração de loop interno).
- `move_*` é trivial sem BFS (~0.1 ms).
- `render` depende de `tput` ou ANSI inline (~0.5 ms inline, ~12 ms com tput).
- `sleep_for_tick` é o resto.

**Sleep não é "puramente espera":** o timeout é controlado pelo kernel, com granularidade ~1 ms. Pedir 1 ms pode dormir 1.5 ms. Pedir 0.0001 ms é arredondado pra cima.

## 7.3 Bash 4 fallback

```bash
if [[ -n "${EPOCHREALTIME:-}" ]]; then
    now_ms() {
        local sec_us="${EPOCHREALTIME/.}"
        echo $((sec_us / 1000))
    }
elif command -v python3 >/dev/null; then
    now_ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
else
    now_ms() { date +%s%3N; }    # GNU date apenas
fi
```

**Trade-offs:**
- `EPOCHREALTIME` (bash 5): builtin, ~0 overhead.
- `python3`: forka, ~30 ms — inviável em hot loop.
- `date +%s%3N`: forka, ~3 ms; só GNU date.

**Portabilidade:** `date +%s%3N` é GNU; em macOS BSD não funciona. Use `gdate` (Homebrew) ou aceite só precisão de segundo.
