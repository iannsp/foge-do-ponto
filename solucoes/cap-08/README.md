# Soluções — Capítulo 8: Mapas como dados

## 8.1 Mapa de gradiente (BFS reverso multi-fonte)

```bash
distance_map() {
    local -a queue=()
    local -a dist=()
    local x y i

    # Inicializa: paredes têm distância 0; entram na fila
    for ((y=0; y<H; y++)); do
        for ((x=0; x<W; x++)); do
            i=$((y * W + x))
            if [[ -n "${BLOCK[$i]+x}" ]]; then
                dist[$i]=0
                queue+=($i)
            fi
        done
    done

    # BFS multi-fonte
    local head=0
    while (( head < ${#queue[@]} )); do
        local cidx=${queue[$head]}
        head=$((head+1))
        local cd=${dist[$cidx]}
        local cx=$((cidx % W)) cy=$((cidx / W))
        # 4 vizinhos
        for delta in -W W -1 1; do
            local nidx
            case "$delta" in
                -W) (( cy > 0 )) || continue; nidx=$((cidx - W)) ;;
                 W) (( cy < H-1 )) || continue; nidx=$((cidx + W)) ;;
                -1) (( cx > 0 )) || continue; nidx=$((cidx - 1)) ;;
                 1) (( cx < W-1 )) || continue; nidx=$((cidx + 1)) ;;
            esac
            if [[ -z "${dist[$nidx]+x}" ]]; then
                dist[$nidx]=$((cd + 1))
                queue+=($nidx)
            fi
        done
    done
}
```

**Aplicação fora do jogo:** *signed distance fields* em renderização (cada pixel sabe sua distância à superfície mais próxima); rotas de evacuação (cada célula sabe distância à saída); *Dijkstra-maps* em rogue-likes (inimigos seguem o gradiente sem cálculo de path por inimigo).

## 8.2 Serialização de mapa

```bash
dump_map() {
    local x y i
    for ((y=0; y<H; y++)); do
        for ((x=0; x<W; x++)); do
            i=$((y * W + x))
            [[ -n "${BLOCK[$i]+x}" ]] && printf '@' || printf '.'
        done
        printf '\n'
    done
}

load_map() {
    BLOCK=()
    local y=0 line x
    while IFS= read -r line; do
        for ((x=0; x<${#line}; x++)); do
            [[ "${line:$x:1}" == "@" ]] && BLOCK[$((y*W+x))]=1
        done
        y=$((y+1))
    done
}
```

**Borda:** não está no formato. A borda é estruturalmente parte da arena (sempre parede); salvá-la seria redundância. O formato representa só o interior W×H.

## 8.3 Densidade vs esparsidade — benchmark

Crie duas versões:

```bash
# Denso: zera tudo na inicialização
init_dense() {
    BLOCK=()
    for ((i=0; i<W*H; i++)); do BLOCK[$i]=0; done
}
is_block_dense() { [[ "${BLOCK[$(($2*W+$1))]}" == "1" ]]; }

# Esparso: vazio inicialmente
init_sparse() { BLOCK=(); }
is_block_sparse() { [[ -n "${BLOCK[$(($2*W+$1))]+x}" ]]; }
```

Cronometre BFS sobre as duas em mapas idênticos.

**Resultado típico:** esparsa é levemente mais rápida (~5-10%) porque arrays bash com poucos elementos cabem melhor em cache. Em outras linguagens (C, Rust), pode inverter — array denso vetorizado vence sparse hash. **A teoria mente** se você não medir; a implementação interna do array em bash não é o que você imagina.
