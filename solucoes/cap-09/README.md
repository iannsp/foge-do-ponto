# Soluções — Capítulo 9: Geração procedural com restrições

## 9.1 Mais formas — formas como dado

Lista de offsets `(dx, dy)` em relação à origem da forma:

```bash
SHAPES=(
    "0,0 1,0 0,1 1,1"           # 2x2
    "0,0 1,0 2,0 1,1 1,2"       # T (3 horizontais + tronco descendo)
    "0,0 0,1 0,2 1,2"           # L (3 verticais + 1 à direita no fim)
    "1,0 0,1 1,1 2,1 1,2"       # +
)

place_shape_at() {
    local shape_idx=$1 ox=$2 oy=$3
    local pair x y
    for pair in ${SHAPES[$shape_idx]}; do
        IFS=, read x y <<< "$pair"
        local i=$(( (oy+y) * W + (ox+x) ))
        BLOCK[$i]=1
    done
}
```

**Estrutura:** cada forma é uma string de pares `dx,dy`. Validação fica genérica (itera por todos os offsets pra checar conflito). Adicionar uma forma é adicionar uma string. Desacopla "qual é a forma" de "como posicionar".

## 9.2 Conectividade total da arena

Em vez de só `reachable $px $py $ex $ey`, BFS partindo de uma célula livre qualquer e conta visitados. Compara com total de células livres.

```bash
all_connected() {
    # Acha primeira célula livre
    local sx=-1 sy=-1
    for ((y=0; y<H && sx<0; y++)); do
        for ((x=0; x<W; x++)); do
            local i=$((y*W+x))
            if [[ -z "${BLOCK[$i]+x}" ]]; then
                sx=$x; sy=$y; break
            fi
        done
    done
    (( sx < 0 )) && return 0    # tudo bloqueado, "conexo trivialmente"

    # BFS contando visitados
    local -a visited=()
    local sidx=$((sy*W+sx))
    local -a queue=($sidx)
    visited[$sidx]=1
    local head=0 count=1
    # ... BFS expandindo, count++ a cada novo nó ...

    # Compara com total de livres
    local total_free=0
    for ((i=0; i<W*H; i++)); do
        [[ -z "${BLOCK[$i]+x}" ]] && total_free=$((total_free+1))
    done
    (( count == total_free ))
}
```

**Quando vale o custo extra:** simulações de fluido em grade (células isoladas precisam comportamento diferente), análise de mapas pra editores. Pra um jogo de perseguição, não vale — basta jogador↔inimigo.

## 9.3 Spawn dinâmico

```bash
last_spawn=$SECONDS
SPAWN_INTERVAL=20

# No loop:
if (( SECONDS - last_spawn >= SPAWN_INTERVAL )); then
    if try_spawn_island; then
        last_spawn=$SECONDS
    fi
fi

try_spawn_island() {
    local attempts=0
    while (( attempts < 50 )); do
        attempts=$((attempts+1))
        local sw=$((2 + RANDOM % 3))
        local sh=$((2 + RANDOM % 3))
        local ox=$((1 + RANDOM % (W - sw - 1)))
        local oy=$((1 + RANDOM % (H - sh - 1)))

        # Distância mínima 3 do jogador e do inimigo
        local dx=$((ox - px)) dy=$((oy - py))
        local d_player=$(( ${dx#-} + ${dy#-} ))
        (( d_player < 3 )) && continue

        dx=$((ox - ex)); dy=$((oy - ey))
        local d_enemy=$(( ${dx#-} + ${dy#-} ))
        (( d_enemy < 3 )) && continue

        # ... validação local de não-overlap ...
        # ... checagem de conectividade depois de "imaginar" colocada ...

        # Se passar, marca + redesenha
        # ...
        return 0
    done
    return 1
}
```

**Quebra a estabilidade da estratégia:** sim, dependendo da implementação. Mitigação clássica: animação de "chegando" — a célula pisca por 1 segundo antes de virar parede, dando tempo do jogador reagir. Em terminal, alterne entre `~` e ` ` por alguns ticks antes do `@` final.
