# Capítulo 10 — O dia em que a heurística não bastou

> "Heurística é uma promessa de que o futuro é como o passado. Quando o futuro tem uma parede no meio, alguém precisa olhar mais longe."

## A cena

Você terminou o capítulo passado e rodou o jogo, animado pra ver o que a geração procedural ia entregar. A primeira partida foi promissora: três ilhas espalhadas, simétricas, parecendo uma sala de ginástica. Você correu pela borda. O `o` veio na sua direção, naturalmente. Bateu numa ilha. *Parou.* Você seguiu correndo. Ele continuou parado, decidindo a cada tick que precisava ir pra direita, sendo bloqueado, decidindo de novo no tick seguinte, parado.

Você fugiu por trinta segundos sem qualquer ameaça. Olhou pro relógio: faltava meio minuto. Parou no canto oposto da arena e *esperou*. Quando o cronômetro estourou, ganhou. Sem suar.

A IA do capítulo 5 era boa enquanto o mundo era plano. O capítulo 9 entregou o mundo com paredes. A IA quebrou. Esse capítulo é sobre o consertar, e sobre o tipo de algoritmo que existe pra essa classe de problemas.

## O problema

A heurística do eixo dominante toma decisões usando apenas dois números: `dx` e `dy`. Ela não sabe que existe uma ilha entre o inimigo e o jogador. Ela não tem como saber — ela é uma regra local, e o mundo agora tem geometria global.

Você precisa de um algoritmo que **explore** o mundo o suficiente pra descobrir o caminho mais curto entre o inimigo e o jogador, contornando obstáculos. Em grade uniforme (cada movimento custa o mesmo), com obstáculos discretos (paredes ou nada), o algoritmo correto chama-se **BFS** — *breadth-first search*. Você já viu uma versão dele no capítulo 9, pra checar conectividade. Aqui vai usar uma versão *ligeiramente mais elaborada*: além de descobrir *se* chega, você precisa saber *por onde*.

A pergunta secundária é se isso vai caber no orçamento de tempo do jogo. BFS sobre 800 células em bash custa ~30 ms (você mediu no capítulo 7). Se o inimigo move em todo tick, e o tick é 30 ms, BFS *engole o tick inteiro*. Tem que rodar com menos frequência. O `ENEMY_COOLDOWN=4` que você definiu por equilíbrio de gameplay agora vira também aliado de performance. Sortuda coincidência? Não — cooldown e custo de IA andam juntos por design em quase todo jogo.

## Diagnóstico

### BFS, DFS, A*, Dijkstra: a árvore de escolhas

Quando alguém te pergunta "qual algoritmo de pathfinding usa?", a resposta certa começa com "qual é a estrutura do grafo?". Existem quatro candidatos comuns, e a escolha é mecânica:

| Algoritmo | Garante caminho ótimo? | Custo | Quando faz sentido |
|-----------|:----------------------:|-------|---------------------|
| DFS       | Não                    | Baixo | "Achar qualquer caminho" — labirintos, exploração |
| BFS       | Sim, em grade uniforme | Médio | Grade uniforme com poucos obstáculos |
| Dijkstra  | Sim, com pesos         | Alto  | Arestas com custos diferentes (terreno lento) |
| A*        | Sim, com heurística    | Variável | Mapas grandes onde BFS explora demais |

Pro nosso jogo: grade uniforme, obstáculos discretos, mapa pequeno. **BFS** é o ponto certo. Não é a escolha mais rápida possível (A* costuma ganhar em mapas maiores), mas é a mais simples que ainda é ótima. Em 40×20, a diferença é irrelevante.

DFS está fora porque ele acha *um* caminho, não o *mais curto*. O inimigo seguindo um caminho não-ótimo te alcançaria menos vezes do que deveria — você sentiria que ele é "burro mas teimoso". É a pior combinação.

Dijkstra é exagero quando todos os custos são 1. Ele degenera em BFS, com mais código.

A* usa uma heurística (tipo distância de Manhattan ou Chebyshev) pra decidir qual nó explorar primeiro, e em mapas grandes pula trabalho. Em 40×20 o ganho é marginal e o código é mais complexo. Vai pra reserva técnica do capítulo 14 ("pra onde ir agora").

### Conectividade vs pathfinding: a diferença está nos *parents*

O BFS do capítulo 9 só queria responder "esses dois pontos estão conectados?". Bastava visitar o grafo a partir da origem e checar se o destino aparece.

Aqui você quer mais: **por onde**? Especificamente, qual é a *primeira célula* que o inimigo deve pisar pra estar no caminho ótimo até o jogador.

A técnica é antiga e elegante: durante o BFS, sempre que você adiciona um vizinho `n` à fila a partir do nó atual `c`, você guarda `parent[n] = c`. Quando o BFS encontra o destino, você "volta" do destino até a origem seguindo os parents — e o primeiro nó depois da origem nessa cadeia é o passo a dar.

```
  origem ←── ←── ←── destino
   c0   c1   c2   c3
```

Os parents montam uma árvore enraizada na origem, com o destino numa folha. Caminhar do destino pra raiz te dá o caminho reverso. Pra pegar o primeiro passo, você caminha até `cur == origem` e guarda o `prev` — esse é o passo.

```bash
local cur=$tidx prev=$tidx
while (( cur != sidx )); do
    prev=$cur
    cur=${parent[$cur]}
done
# prev agora é o primeiro passo após a origem
```

Note que você *não precisa* reconstruir o caminho inteiro. Em jogos top-down, o inimigo move uma célula por vez e na próxima decisão re-roda o BFS — o jogador pode ter se mexido. Cachear caminho completo é otimização que adiciona código sem benefício claro nesse projeto. Vai como exercício avançado.

### Estruturas de dados: três arrays e um inteiro

A versão de BFS otimizada pra bash usa três arrays e um contador:

- **`queue`** — array que cresce com `+=()`. Nunca encolhe.
- **`head`** — inteiro que aponta pra próximo elemento da fila a processar. Você incrementa em vez de remover do array. (Truque já usado no capítulo 9.)
- **`visited`** — array indexado linear pelo `idx` da célula. Esparso. `visited[$nidx]=1` marca, `${visited[$nidx]+x}` testa.
- **`parent`** — array indexado linear, mesmo padrão. Valor é o `idx` do nó pai.

Por que arrays indexados e não associativos? Performance. `BLOCK[$idx]` em bash é mais rápido que `BLOCK["$idx"]` — o primeiro é lookup direto em vetor, o segundo passa por hash. Em BFS rodando 800 vezes, a diferença é da ordem de 50% no tempo total. Mediu, importa.

### Vizinhança em quatro instâncias

Vizinhança 4-direcional num grid pode ser escrita como loop ou como quatro blocos quase idênticos. Loop é mais limpo:

```bash
for d in -W W -1 1; do            # cima, baixo, esquerda, direita
    nidx=$((cidx + d))
    # validações + push
done
```

Mas: bordas. Se `cidx` está na coluna 0, o vizinho "esquerda" (`cidx - 1`) é a *última coluna da linha de cima*. Aritmética de inteiros não respeita bordas de matriz; você tem que testar.

A versão que respeita borda fica meio feia, e você acaba escolhendo entre:

- **Loop com testes condicionais por direção.** Compacto, mas o teste de borda complica.
- **Quatro blocos `if` separados.** Verboso, mas cada teste de borda fica óbvio.

Pra esse projeto, escolhi os quatro blocos. É o tipo de feiúra que vale: cada vizinho tem seu teste explícito (`if (( cy > 0 ))`, `if (( cx < W-1 ))`), e fica imediatamente legível. Em código de bash mais maduro, você poderia tabular os deltas com testes de borda em uma estrutura, mas pra um BFS isolado é overkill.

### Custo de operação

BFS sobre arena 40×20:

- **Pior caso:** visita todas as 800 células, cada uma com até 4 vizinhos: 3200 operações.
- **Caso médio:** mapa esparso, alvo a meia-distância: ~400 operações.
- **Tempo em bash:** medido em ~30 ms na máquina onde escrevi o livro. Vai variar.

Esses 30 ms são gastos só nos ticks em que o inimigo move — a cada `ENEMY_COOLDOWN=4` ticks. Em ticks normais, o loop é leve. A média ponderada do tempo gasto por tick:

```
30ms × 1/4 + 0ms × 3/4 = 7.5ms / tick
```

Adicionado ao overhead base do tick (poucos ms), você ainda está na faixa dos 20 ms de tick efetivo. Latência média de input: ~10 ms. Confortável.

Se BFS engasga, três caminhos:

1. **Aumentar `ENEMY_COOLDOWN`.** Inimigo move menos vezes. BFS roda menos vezes.
2. **Cachear o caminho.** BFS retorna lista de passos, inimigo segue por N moves antes de re-rodar.
3. **Trocar por A*.** Heurística pra explorar menos.

Você não precisa de nenhum dos três se medir e estiver dentro do orçamento.

## A solução

A função `bfs_next_step` retorna o passo (`bfs_dx`, `bfs_dy`) via variáveis globais. Padrão "out parameter" — bash não tem retorno de tuplas, e `echo` + `$(...)` forka. Sai mais barato escrever e ler globals.

```bash
bfs_dx=0
bfs_dy=0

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
```

E o `move_enemy` fica drasticamente mais simples — toda a complexidade migrou pro BFS:

```bash
move_enemy() {
    bfs_next_step $ex $ey $px $py
    (( bfs_dx == 0 && bfs_dy == 0 )) && return    # alvo inalcançável
    local nx=$((ex + bfs_dx))
    local ny=$((ey + bfs_dy))
    put_cell $ex $ey ' '
    ex=$nx; ey=$ny
    put_cell $ex $ey 'o'
}
```

Note que `move_enemy` não checa colisão de borda nem `is_block`. Por quê? Porque o BFS, *por construção*, só retorna passos válidos: nunca atravessa parede, nunca sai da arena. Se o BFS disse "vai pra norte", norte é livre. Trust the algorithm.

Rode. O `o` agora *te alcança*. Quando você se esconde atrás de uma ilha, ele dá a volta. Quando você corre num corredor, ele segue. Quando você troca de direção pra confundir, ele recalcula instantaneamente — porque o BFS roda novo a cada movimento dele. Você não tem mais como se esconder atrás de geometria. O jogo virou *jogo*.

## A lição

A lição grande:

> **A diferença entre heurística e busca é a diferença entre olhar pra dentro e olhar pra fora.**

Heurística decide com base no estado *imediato*: "minha posição, posição do alvo, regra simples". Busca decide com base no *estado do mundo*: "explorar todo o universo de movimentos possíveis até achar o melhor". As duas atravessam a mesma reta abstrata: *quanto contexto você incorpora na decisão*.

Heurística é barata e funciona quando o mundo é plano (sem obstáculos, sem ambiguidade). Busca é cara e necessária quando o mundo tem geometria que a heurística não vê. A regra empírica do desenvolvimento, a mesma do capítulo 5:

> **Comece heurístico. Troque por busca quando o caso de quebra apareça e doa.**

Esse padrão aparece em todo lugar:

- **Compiladores:** *peephole optimization* (heurística local) vs *dataflow analysis* (busca global). LLVM usa as duas, em ordem.
- **Routers de rede:** *hop count* (heurística) vs *shortest-path tree* (Dijkstra). Internet usa as duas, em ordem.
- **Caches:** *LRU* (heurística) vs *workload-aware admission* (busca em access patterns). Sistemas modernos usam as duas, em ordem.
- **Sistemas de recomendação:** *collaborative filtering* (heurística por similaridade local) vs *embeddings completos* (busca em espaço de alta dimensão). Você usa as duas, em ordem.

A receita é sempre a mesma: heurística primeiro, observa quebra, busca substitui. Não pulando a heurística — porque ela costuma ser suficiente em 90% dos casos, e o código é 10× menor.

A segunda lição é técnica:

> **Reconstrução por parent pointers é o padrão universal pra "como cheguei aqui?".** Você vê em git (cada commit aponta pro parent), em undo stacks, em debugging de chamadas (stack trace), em implementações de A*, Dijkstra, e quase todo algoritmo de busca.

E a terceira, sobre confiança em código:

> **Quando uma camada garante uma invariante, as camadas que dependem dela podem assumi-la sem re-verificar.** O `move_enemy` não checa borda nem `is_block` porque o BFS prometeu que só retorna passos válidos. Se você re-checar, está duplicando lógica e potencialmente discordando dela. Ou você confia, ou você não tem a invariante. Não há meio-termo saudável.

## Exercícios

1. **A\* com heurística Manhattan.** Substitua BFS por A* usando `|dx| + |dy|` como heurística admissível. Em arena 40×20 livre, quão menor fica o número de nós explorados? Mede e compara. Em arena com muitas ilhas, a diferença muda?

2. **Pathfinding com pesos.** Imagine que algumas células custam 2 (pântano), outras 1 (terreno normal). BFS não serve mais — ele assume custo uniforme. Como modificar pra Dijkstra? (Dica: `queue` deixa de ser FIFO simples, vira *priority queue*.) Rascunhe a estrutura — não precisa implementar inteiro, só desenhar o que muda.

3. **BFS bidirecional.** Roda dois BFSes simultâneos: um a partir da origem, outro a partir do destino. Quando se encontram no meio, você tem caminho. Pior caso: visita 2 × N/2 células = N. Caso médio: drasticamente menos. Esboce a estrutura de dados e a condição de parada — o detalhe difícil é "onde os dois BFSes se cruzam".

---

> Snapshot relevante: `git checkout cap-10` — fim das ferramentas avançadas, marco real do desenvolvimento. Cobertura: BFS pra pathfinding com reconstrução de caminho via parent pointers, integração com `ENEMY_COOLDOWN` pra caber no orçamento, `move_enemy` reescrito confiando no algoritmo. A IA agora é uma *adversária* de fato.
