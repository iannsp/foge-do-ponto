# Apêndice D — Exercícios e soluções

> 42 exercícios, 14 capítulos, três por capítulo. Aqui vão as soluções comentadas.

Cada solução é um esboço, não a forma definitiva. Em vários casos há mais de uma resposta correta — apresento a que considero mais didática. Se você chegou em outra, *especialmente se ela é melhor*, ótimo: isso é o sinal de que o exercício serviu.

As soluções pressupõem que você está partindo do estado do código no fim do capítulo correspondente.

---

## Capítulo 1 — O contrato com o terminal

### 1.1 Cursor maluco

Desenhe `*` em posição aleatória a cada tecla, até apertar `q`.

```bash
#!/usr/bin/env bash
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
```

**Discussão:** `RANDOM % N` enviesa pra valores baixos quando N não divide 32768. Pra N pequeno (< 100) o erro é desprezível. Em produção, use `shuf -i` ou `od /dev/urandom`.

### 1.2 Cleanup pra valer

Inverta a ordem do cleanup pra restaurar cursor antes do stty:

```bash
cleanup() {
    printf '\033[?25h\033[0m'        # primeiro o que é independente
    stty "$STTY_BACKUP" 2>/dev/null  # depois o stty
}
```

**Por que `kill -9` não dispara trap:** SIGKILL é tratado pelo kernel, não chega ao processo. Não há jeito do trap rodar — o processo é encerrado abruptamente. A única defesa é não causar a situação onde alguém precisa enviar SIGKILL (ou ter um wrapper externo que cleane).

### 1.3 Detector de seta

```bash
read -rsn1 k
if [[ "$k" == $'\033' ]]; then
    read -rsn2 -t 0.01 rest    # le mais 2 bytes com timeout
    case "$rest" in
        '[A') echo "SETA: cima" ;;
        '[B') echo "SETA: baixo" ;;
        '[C') echo "SETA: direita" ;;
        '[D') echo "SETA: esquerda" ;;
        '')   echo "ESC sozinho" ;;
        *)    echo "Sequência desconhecida: $rest" ;;
    esac
else
    echo "OUTRA: $k"
fi
```

**Ambiguidade do Esc:** sem timeout, o `read -rsn2` bloqueia esperando bytes que não vão chegar. Com timeout (0.01s = 10ms), a sequência completa de uma seta sempre chega antes, e Esc puro causa timeout.

---

## Capítulo 2 — Vinte vezes por segundo

### 2.1 Mede tua latência

```bash
last_key_time=""
read_input() {
    local k
    last_dir=""
    while read -rsn1 -t 0.001 k; do
        last_key_time="$EPOCHREALTIME"
        last_dir="$k"
    done
}

# No render_frame (ou após o move_player):
if [[ -n "$last_key_time" ]]; then
    now="$EPOCHREALTIME"
    elapsed_ms=$(awk -v a="$last_key_time" -v b="$now" 'BEGIN{printf "%.1f", (b-a)*1000}')
    printf '\033[H\033[KLat: %s ms' "$elapsed_ms"
    last_key_time=""
fi
```

**O que esse número inclui:** tempo entre apertar tecla e o `read` retornar, mais tempo até o render do frame. Inclui: drain do buffer, processamento da tecla, todas as operações do tick até esse ponto. **Não inclui:** atraso entre keypress físico e byte chegar no buffer (que é <1 ms), nem latência do display do terminal (que pode ser 8-16 ms em monitores típicos).

### 2.2 Tick adaptativo

```bash
while true; do
    t0=$EPOCHREALTIME
    read_input
    update_world
    render_frame
    t1=$EPOCHREALTIME
    elapsed=$(awk -v a="$t0" -v b="$t1" 'BEGIN{print b-a}')
    sleep_for=$(awk -v t="$TICK" -v e="$elapsed" 'BEGIN{print (t > e) ? t - e : 0}')
    sleep "$sleep_for"
done
```

Se o tick demora mais que TICK, o `sleep` recebe 0 (não dorme). O loop dispara na próxima iteração imediatamente. Você está em "modo overrun" — não recupera o tempo perdido, mas também não atrasa indefinidamente. Pra recuperar, você acumularia o débito e dormiria menos nos próximos ticks (dificultoso em bash).

### 2.3 Drain limitado

```bash
read_input() {
    local k count=0
    last_dir=""
    while (( count < 5 )) && read -rsn1 -t 0.001 k; do
        case "$k" in
            w|W) last_dir=U ;;
            # ...
        esac
        count=$((count + 1))
    done
}
```

**Perdido vs atrasado:** com cap, teclas além do limite *ainda estão no buffer* — vão ser processadas no próximo tick. O efeito é "atrasado", não "perdido". Pra ser "perdido", você teria que `read` e descartar, ou usar `stty flush`. **Quando cap faz sentido:** jogos onde acumular comandos é cheating (mashing). **Quando atrapalha:** typed input em terminal config — você quer todas as teclas, em ordem, sempre.

---

## Capítulo 3 — O primeiro frame

### 3.1 Marca d'água

A pergunta é onde colocar — três opções:

- **Dentro de `draw_arena`:** simples, mas acopla "marca d'água" com "borda". Se você quiser variar a marca em outra arena, vira refactor.
- **Logo depois de `draw_arena`:** desacoplado, mas obriga a ordem certa no setup.
- **Função separada `draw_watermark`:** mais código, mas explicita a intenção. Recomendado.

```bash
draw_watermark() {
    put_cell $((W-2)) $((H-2)) 'O'
}

# No setup:
draw_arena
draw_watermark
```

### 3.2 Pisca-pisca

```bash
tick_count=0
while true; do
    if (( tick_count % 2 == 0 )); then
        put_cell $px $py '#'
    else
        put_cell $px $py ' '
    fi
    tick_count=$((tick_count + 1))
    sleep "$TICK"
done
```

**Por que é péssima ideia:** pisca a 10 Hz (com tick 0.1s), o cérebro registra como falha visual constante. Em ação rápida, você perde de vista o jogador metade do tempo. **Quando seria razoável:** indicador de status de power-up (jogador invencível pisca por 2 segundos), feedback de aviso (HUD pisca quando vida baixa). Piscar momentâneo, não estado permanente.

### 3.3 HUD parcial

```bash
draw_hud_static() {
    printf '\033[%d;1HTempo: --s  |  WASD: mover  |  Q: sair' $((H+2))
}

update_hud_time() {
    printf '\033[%d;8H%2d' $((H+2)) "$remaining"
}
```

A versão estática (com "--") roda uma vez no setup. A `update_hud_time` posiciona o cursor exatamente onde os dois caracteres do tempo vão, sobrescreve só esses, e segue. Você nunca reescreve "Tempo:" nem o resto. Render incremental aplicado a HUD.

---

## Capítulo 4 — Quem controla quem

### 4.1 Setas também

```bash
read_input() {
    local k k2 k3
    last_dir=""
    while read -rsn1 -t 0.001 k; do
        if [[ "$k" == $'\033' ]]; then
            read -rsn1 -t 0.005 k2 || continue
            [[ "$k2" != "[" ]] && continue
            read -rsn1 -t 0.005 k3 || continue
            case "$k3" in
                A) last_dir=U ;;
                B) last_dir=D ;;
                C) last_dir=R ;;
                D) last_dir=L ;;
            esac
        else
            case "$k" in
                w|W) last_dir=U ;;
                # ... resto igual
            esac
        fi
    done
}
```

**Ambiguidade do Esc:** se o usuário aperta Esc puro, o `read` de `k2` dá timeout — `continue` ignora. Você não consegue distinguir "Esc puro" de "Esc com lag". Em jogo, ignorar Esc geralmente é OK. Se quiser usar Esc como "pause", aceite ambiguidade ou aumente o timeout.

### 4.2 Modifier de velocidade

```bash
case "$k" in
    w) last_dir=U; speed=1 ;;
    W) last_dir=U; speed=2 ;;
    # ... etc
esac

move_player() {
    for ((i=0; i<speed; i++)); do
        # ... lógica de movimento ...
    done
}
```

**Quebra a invariante:** "uma célula por tick" agora vira "1 ou 2". Reformule: "*até* `speed` células por tick". O ganho é responsividade pra movimento longo; o custo é que detecção de colisão precisa rodar entre cada célula intermediária (senão o jogador "atravessa" o inimigo).

### 4.3 Wrap toroidal

```bash
move_player() {
    local nx=$px ny=$py
    case "$last_dir" in
        U) ny=$((py-1)) ;;
        D) ny=$((py+1)) ;;
        L) nx=$((px-1)) ;;
        R) nx=$((px+1)) ;;
        *) return ;;
    esac
    nx=$(( (nx + W) % W ))         # wrap horizontal
    ny=$(( (ny + H) % H ))
    put_cell $px $py ' '
    px=$nx; py=$ny
    put_cell $px $py '#'
}
```

**Mudança de gênero:** com wrap, "encurralar nos cantos" some — não há canto. O jogo vira mais "Pac-Man que Asteroids". A IA do inimigo precisa considerar caminho mais curto pelo wrap (BFS num torus), o que é tecnicamente diferente. Substancial.

---

## Capítulo 5 — A IA mais ingênua que existe

### 5.1 Tie-breaking aleatório

```bash
move_enemy() {
    # ... cálculo de adx, ady, sx, sy ...
    if (( adx > ady )); then
        nx=$((ex + sx))
    elif (( ady > adx )); then
        ny=$((ey + sy))
    else
        # empate: aleatório
        if (( RANDOM % 2 )); then
            nx=$((ex + sx))
        else
            ny=$((ey + sy))
        fi
    fi
    # ... aplicar movimento ...
}
```

**Mais fácil ou mais difícil?** Ligeiramente *mais difícil*. O determinismo da heurística "X primeiro" cria padrões previsíveis que o jogador aprende a explorar. Com aleatório, ele perde o padrão e precisa reagir mais.

### 5.2 Cooldown adaptativo

```bash
get_cooldown() {
    local elapsed=$((SECONDS - start_secs))
    if (( elapsed < 20 )); then
        echo $((4 - elapsed / 10))    # 4 → 3 → 2
    else
        echo 2
    fi
}

# No loop:
COOLDOWN=$(get_cooldown)
if (( tick_count % COOLDOWN == 0 )); then
    move_enemy
fi
```

**Sensação:** "pressão crescente" funciona se o jogador percebe — você precisa visibilizar (por exemplo, mudar cor do `o` ou do HUD aos 10 e 20 segundos). Sem feedback, ele só sente "o jogo de repente ficou difícil" sem entender por quê. Adicione ao menos um cue visual.

### 5.3 Heurística com preview

```bash
move_enemy() {
    # ... calcular sx, sy ...
    local nx ny
    if (( adx >= ady )); then
        nx=$((ex + sx))
        if is_block $nx $ey || (( nx < 0 || nx >= W )); then
            # eixo dominante bloqueado, tenta secundário
            ny=$((ey + sy))
            if (( ny < 0 || ny >= H )) || is_block $ex $ny; then
                return    # ambos bloqueados, fica parado
            fi
            nx=$ex
        else
            ny=$ey
        fi
    else
        # simétrico no eixo Y
        # ...
    fi
    # aplicar movimento
}
```

**Limitação:** essa heurística melhorada ainda fica presa em becos em U. Coloque uma ilha em forma de U virada pro inimigo e ele oscila entre as duas paredes do U. Pra resolver de verdade, você precisa de busca — capítulo 10.

---

## Capítulo 6 — Quando colidem

### 6.1 Detectar swap

```bash
# Antes de mover qualquer um, salva posições
local px_old=$px py_old=$py
local ex_old=$ex ey_old=$ey

move_player
# Se trocaram de células:
if (( px == ex_old && py == ey_old && ex == px_old && ey == py_old )); then
    end_lose
fi

# (Depois move_enemy também checa swap simétrico)
```

**Quão fácil é provocar:** difícil. Exige que o inimigo decida ir pra `(px, py)` no exato tick que o jogador decide ir pra `(ex, ey)`, e que ambos consigam mover. Em arena vazia com player 4-dir e enemy 4-dir mesma velocidade, é raríssimo.

### 6.2 Vitória parcial

```bash
score=0

# Em cada tick (ou periodicamente):
score=$((score + 1))    # 1 ponto por tick sobrevivido (ajuste constante)

# Após mover inimigo:
local d=$(( ${px#-} - ${ex#-} ))   # NÃO funciona — bash não tem abs assim direto
local dx=$((px - ex)) dy=$((py - ey))
local adx=${dx#-} ady=${dy#-}
if (( adx + ady == 1 )); then
    score=$((score + 50))
fi
```

**Onde checar adjacência:** depois do `move_enemy`. A lição do capítulo: cheque invariantes depois de cada transição. Adjacência é uma invariante que pode mudar com movimento — então cheque após movimento.

### 6.3 Animação de derrota

```bash
end_lose() {
    for ((i=0; i<3; i++)); do
        put_cell $px $py 'X'
        sleep 0.08
        put_cell $px $py ' '
        sleep 0.08
    done
    put_cell $px $py 'X'
    result="..."
    sleep 0.3
    exit 0
}
```

**Duração total:** 3 × (0.08 + 0.08) + 0.3 = 0.78 segundos. Atrapalha algum timing? Não — `end_lose` chama `exit`, então o loop principal já parou. Os sleeps são "tempo perdido visualmente", não "tempo perdido no jogo".

---

## Capítulo 7 — Performance: o primeiro grande puzzle

### 7.1 Mede tu mesmo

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
        printf '\033[%d;30HAvg: %dus' $((H+2)) "$avg_us"
        total_us=0; tick_count_perf=0
    fi
    # ... sleep ...
done
```

**Bate com a previsão?** Geralmente sim, com erro de 20-30% (overhead da medida em si). Se mediu 18 ms onde a teoria previa 12 ms, está dentro da faixa.

### 7.2 Profile por fase

```bash
t0=$EPOCHREALTIME
read_input
t1=$EPOCHREALTIME
move_player
move_enemy
t2=$EPOCHREALTIME
render
t3=$EPOCHREALTIME
sleep_for_tick
t4=$EPOCHREALTIME
```

Calcule deltas pra cada fase, acumule, divida por N. Onde está o tempo? Geralmente: `read_input` é dominado pelo timeout do `read -t 0.001` (~1 ms por iteração); `move_*` é trivial sem BFS; `sleep_for_tick` é o resto. **Sleep não é "puramente espera":** o timeout é controlado pelo kernel, com granularidade típica de ~1 ms. Pedir 1 ms pode dormir 1.5 ms. Pedir 0.001 ms é arredondado pra cima. Saiba disso.

### 7.3 Bash 4 fallback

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

**Trade-offs:** EPOCHREALTIME (bash 5) é builtin, ~0 overhead. Python forka, ~30 ms overhead — inviável em hot loop. `date +%s%3N` forka, ~3 ms — caro mas o melhor sem upgrade. **Portabilidade:** `date +%s%3N` é GNU; em macOS BSD não funciona.

---

## Capítulo 8 — Mapas como dados

### 8.1 Mapa de gradiente

BFS reverso, partindo de todas as paredes ao mesmo tempo:

```bash
distance_map() {
    local -a queue=()
    local -a dist=()
    # Inicializa: paredes têm distância 0; entram na fila
    for ((y=0; y<H; y++)); do
        for ((x=0; x<W; x++)); do
            local i=$((y*W+x))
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
        # ... 4 vizinhos: se sem distância ainda, distance = cd+1, push ...
    done
}
```

**Aplicação fora do jogo:** *signed distance fields* em renderização (cada pixel sabe sua distância ao objeto mais próximo); evacuação de prédios (cada célula sabe distância à saída mais próxima); Dijkstra-maps em rogue-likes (inimigos seguem o gradiente).

### 8.2 Serialização

```bash
dump_map() {
    for ((y=0; y<H; y++)); do
        for ((x=0; x<W; x++)); do
            local i=$((y*W+x))
            [[ -n "${BLOCK[$i]+x}" ]] && printf '@' || printf '.'
        done
        printf '\n'
    done
}

load_map() {
    BLOCK=()
    local y=0
    while IFS= read -r line; do
        local x=0
        for ((x=0; x<${#line}; x++)); do
            [[ "${line:$x:1}" == "@" ]] && BLOCK[$((y*W+x))]=1
        done
        y=$((y+1))
    done
}
```

**Borda:** não está no formato — o formato representa só o interior W×H. A borda é estruturalmente parte da arena (sempre parede), não dado. Salvar a borda seria redundância.

### 8.3 Densidade vs esparsidade

Construa duas versões de `is_block` (uma com `BLOCK[$i]=0`/`1` em todas as 800 posições, outra esparsa) e cronometre BFS.

**Resultado típico:** a versão esparsa é levemente mais rápida porque arrays bash, com poucos elementos, ocupam menos memória e cabem melhor em cache. A diferença é pequena (~5-10%). Em outras linguagens (C, Rust), o resultado pode inverter — array denso vetorizado é mais rápido que sparse hash. **A teoria mente** porque a implementação interna do array em bash não é o que você imagina. Mediu, sabe.

---

## Capítulo 9 — Geração procedural com restrições

### 9.1 Mais formas

Forma como dado: lista de offsets `(dx, dy)` em relação à origem.

```bash
SHAPES=(
    "0,0 1,0 0,1 1,1"          # 2x2
    "0,0 1,0 2,0 1,1 1,2"      # T
    "0,0 0,1 0,2 1,2"          # L
    "1,0 0,1 1,1 2,1 1,2"      # +
)

place_shape() {
    local shape="${SHAPES[$((RANDOM % ${#SHAPES[@]}))]}"
    local ox=$1 oy=$2
    local pair x y
    for pair in $shape; do
        IFS=, read x y <<< "$pair"
        local i=$(( (oy+y)*W + (ox+x) ))
        BLOCK[$i]=1
    done
}
```

**Estrutura:** lista de pares de offsets. Você ganha extensibilidade — adicionar uma forma é adicionar uma string. A validação fica mais elaborada (precisa iterar por todos os offsets pra checar conflito), mas é um único loop genérico.

### 9.2 Conectividade total

Ao invés de checar `reachable $px $py $ex $ey`, use BFS partindo de uma célula livre qualquer e conte quantas células ela alcança. Compare com total de células livres. Se não bater, há mais de uma componente.

```bash
all_connected() {
    # achar primeira célula livre
    local sx=0 sy=0
    # ... BFS dela ...
    # contar visited
    # se visited_count == (W*H - num_blocks), tudo conexo
}
```

**Quando vale:** simulações de fluido, onde células isoladas precisam comportamento especial. Pra um jogo de perseguição, "jogador→inimigo" basta — células livres ilhadas não atrapalham gameplay.

### 9.3 Spawn dinâmico

```bash
last_spawn=$SECONDS
while true; do
    # ... loop normal ...
    if (( SECONDS - last_spawn >= 20 )); then
        try_spawn_island
        last_spawn=$SECONDS
    fi
done

try_spawn_island() {
    # tenta posicionar com restrições estritas:
    # - distância mínima de 3 do jogador
    # - distância mínima de 3 do inimigo
    # - não bloqueia caminho jogador↔inimigo
    # se falha em N tentativas, desiste silenciosamente
}
```

**Melhora ou quebra estabilidade:** depende do feel. Spawn que aparece "do nada" pode parecer injusto se o jogador estava planejando rota através daquela área. Mitigação: animação de "chegando" (tile pisca por 1s antes de virar parede), dando tempo de reagir.

---

## Capítulo 10 — O dia em que a heurística não bastou

### 10.1 A* com Manhattan

Substitua a fila simples por *priority queue* ordenada por `f = g + h`, onde `g` é distância da origem e `h = |dx| + |dy|` é estimativa até o destino. Em bash, não tem PQ nativo — você simula com array ordenado por inserção, ou aceita custo de re-ordenar.

**Comparação típica em arena 40×20 livre:** BFS visita ~800 nós (todos), A* visita ~50-100. **Em arena com muitas ilhas:** diferença diminui — a heurística manhattan superestima distância em mapas com obstáculos, fazendo A* explorar mais nós.

### 10.2 Pathfinding com pesos

Dijkstra: extends BFS substituindo a fila FIFO por **priority queue** ordenada por distância acumulada. Cada nó tem `dist[i]` (atualizado quando achamos caminho mais curto) e `parent[i]`. Quando processamos um nó, atualizamos vizinhos com `dist[v] = min(dist[v], dist[u] + weight(u,v))`.

Em código:

```
queue = [(0, source)]   # (distance, node)
while queue:
    pop minimum
    for each neighbor:
        new_dist = current_dist + edge_weight
        if new_dist < dist[neighbor]:
            dist[neighbor] = new_dist
            parent[neighbor] = current
            push (new_dist, neighbor)
```

A *priority queue* é o coração — estrutura de dados que torna Dijkstra possível. Em bash, não tem nativa — você reimplementa, ou aceita O(n²) ordenando array em cada pop.

### 10.3 BFS bidirecional

Dois BFSes simultâneos: um da origem (`fwd`), outro do destino (`bwd`). Cada um tem sua fila e seus visitados. A cada iteração do loop principal, expanda um nó de cada. Pare quando um BFS visitar um nó *já visitado pelo outro* — esse é o ponto de encontro.

Detalhe difícil: descobrir o ponto de encontro requer testar `if visited_bwd[node]` ao adicionar `node` ao `visited_fwd` (e vice-versa). Pra reconstruir caminho, você precisa do `parent` dos dois BFSes — um pra ir do meio até origem, outro pra ir do meio até destino.

**Pior caso:** N nós (compara com 2×N/2 = N do BFS unidirecional). **Caso médio:** drasticamente menor — em grade aberta, os "fronts" de busca são círculos crescentes, e dois círculos pequenos cobrem menos área que um grande.

---

## Capítulo 11 — Latência percebida vs real

### 11.1 Anti-frustration

```bash
end_lose() {
    local elapsed=$((SECONDS - start_secs))
    if (( elapsed < 5 )); then
        result="Comecou apertado! Tente outra vez."
    elif (( elapsed < 30 )); then
        result="Voce foi pego em ${elapsed}s."
    else
        result="Quase la! Sobreviveu ${elapsed}s."
    fi
    # ...
}
```

**Outros casos especiais:** vitória apertada (último segundo), vitória sem ser perseguido de perto (player ficou no canto), múltiplas mortes seguidas (mensagem encorajadora). Cada caso enriquece o feel sem custar nada.

### 11.2 Trail do inimigo

```bash
declare -a TRAIL_X TRAIL_Y TRAIL_AGE

move_enemy() {
    # ... bfs_next_step ...
    TRAIL_X+=($ex); TRAIL_Y+=($ey); TRAIL_AGE+=(0)
    # move
    # render trail (envelhecer e remover):
    for i in "${!TRAIL_AGE[@]}"; do
        TRAIL_AGE[$i]=$((TRAIL_AGE[$i] + 1))
        if (( TRAIL_AGE[$i] >= 2 )); then
            put_cell ${TRAIL_X[$i]} ${TRAIL_Y[$i]} ' '
            unset 'TRAIL_X[$i]' 'TRAIL_Y[$i]' 'TRAIL_AGE[$i]'
        else
            put_cell ${TRAIL_X[$i]} ${TRAIL_Y[$i]} '.'
        fi
    done
}
```

**Ajuda ou confunde:** ajuda — visualiza onde o `o` *vai estar*, não só onde está. Permite leitura antecipada do path. Pode tornar o jogo *mais fácil* (informação extra), o que talvez não seja desejável. Ajuste o número de ticks do trail pra balancear.

### 11.3 Pulso de tempo

```bash
last_beep_sec=$start_secs
# em cada tick:
current_sec=$((SECONDS - start_secs))
if (( current_sec > last_beep_sec )); then
    printf '\a'
    last_beep_sec=$current_sec
fi
```

**Legal por 5s, enlouquecedor por 60:** confirma. Beep regular vira ruído branco. Reformule: beep apenas nos últimos 10s (pressão crescente), ou apenas na metade da partida (marco). Use sparingly.

---

## Capítulo 12 — Decisões de design como conteúdo

### 12.1 Inverter o dial

Implemente, jogue 5 partidas com cada config, registre o tempo até a derrota:

```
2x2: 60s, 60s, 47s, 60s, 60s    (média ~57.4s)
6x4+: 23s, 41s, 18s, 36s, 28s   (média ~29.2s)
```

(Números fictícios.) **Estatisticamente significativo:** muito. **Subjetivamente:** o jogo *sente* completamente diferente — o de 2×2 é "espera 60 segundos andando aleatoriamente", o de 6×4+ é "decisão a cada 5 segundos". Os dois batem.

### 12.2 Tier de dificuldade

```bash
EASY()    { TICK=0.04; ENEMY_COOLDOWN=5; N_ISLANDS_MAX=3; DURATION=45; }
NORMAL()  { TICK=0.03; ENEMY_COOLDOWN=4; N_ISLANDS_MAX=4; DURATION=60; }
HARD()    { TICK=0.025; ENEMY_COOLDOWN=3; N_ISLANDS_MAX=5; DURATION=90; }
```

**Constantes em todos os tiers:** TICK, COOLDOWN, ISLANDS, DURATION. **Fixas:** W, H (a arena é a mesma). **Insight:** dificuldade não é "uma constante mais agressiva" — é uma combinação que muda o feel. EASY tem tick mais lento (forgiving), inimigo mais lento, menos ilhas; HARD tem o oposto.

### 12.3 `balance.conf`

```bash
# balance.conf
W=40
H=20
TICK=0.03
ENEMY_COOLDOWN=4
DURATION=60
N_ISLANDS_MIN=3
N_ISLANDS_MAX=4

# foge-do-ponto.sh:
source ./balance.conf
```

**Vantagens:** trocar config sem editar script; permite múltiplos presets (`source easy.conf` vs `source hard.conf`); modders ajustam sem mexer em código. **Desvantagens:** dependência adicional; uma pessoa pode `rm balance.conf` por engano. **Quando vale:** se você espera múltiplas configs ativas. Pra hobby, hardcoded é mais simples.

---

## Capítulo 13 — Git como narrativa de decisões

### 13.1 Audite seu próprio histórico

```bash
git log --all --oneline | grep -iE '\b(fix|wip|stuff|minor|asdf|temp)\b' | wc -l
```

Identifique 3 que merecem mensagem melhor — tipicamente, os que envolveram decisão técnica (não só "ajustar typo"). Se você fosse contratado em 2027 e abrisse esse repo, perderia: *por que* foi mudado, qual problema motivou, qual alternativa foi descartada. Essas são as informações que mensagens "fix" sempre apagam.

### 13.2 Reverse engineer

Pega um commit gigante. Conta arquivos mudados, agrupa por tema (testes, UI, lógica de domínio, refactor, etc.). Cada grupo provavelmente é um commit lógico separado. **Regra usada:** se você pudesse reverter um sem quebrar o outro, são commits separados.

### 13.3 Faça a transformação

```bash
git checkout -b clean-history main
git rebase -i HEAD~10
# Edita: marca commits triviais como `fixup`, reescreve mensagens importantes com `reword`,
# reordena se faz sentido cronológico
```

**Tempo típico:** 30-60 minutos pra um branch de 10 commits. **Ganho subjetivo:** depende. Se o branch era seu por 2 semanas, a história provavelmente já está clara na sua cabeça — ganho pequeno. Se vai compartilhar, ganho enorme.

---

## Capítulo 14 — Pra onde ir agora

### 14.1 Escolhe extensão de cada lista

Sem solução única — esse é exercício pessoal. **Diretrizes:**
- Dentro do bash: pega a que te ensina técnica nova, não a que adiciona conteúdo familiar.
- Além do bash: pega a linguagem que você quase usa profissionalmente. Aprende o que muda na transição.
- Além do jogo: anote a técnica e mantenha à vista. Quando aparecer o problema certo no projeto certo, pegue.

**Prazo recomendado:** uma semana pra cada uma. Mais que isso, projeto vira maratona.

### 14.2 Audite esse livro

Sem solução. **O que esperar:** 3 coisas que você "vai usar de fato" — tipicamente render incremental, BFS, narrativa de git. 3 que vão ficar no shelf — tipicamente o feel detalhado e os truques específicos de bash. 3 que você discorda — frequentemente sobre ordem de capítulos ou ênfase.

**Manda pra alguém:** e o feedback é onde o aprendizado acontece duas vezes.

### 14.3 Escreva o capítulo 15

Sem solução. **Sugestões de tópico:**
- O que esse livro deixou de fora deliberadamente
- Uma extensão que você implementou
- Um conceito que tocou de raspão e merecia mais (e.g., escalonamento de tick em sistemas reativos)
- A história paralela de um projeto similar seu

Mil palavras é suficiente. Publica no que estiver à mão (blog, GitHub Pages, gist, post em comunidade). O exercício de escrever sobre o que aprendeu fixa mais do que ler dez livros.

---

> *Boa fuga.*
