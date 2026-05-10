# Capítulo 9 — Geração procedural com restrições

> "Aleatório é fácil. Aleatório-que-funciona é design."

## A cena

Você terminou o capítulo passado com uma ilha desenhada na unha — `set_block 15 8`, `set_block 15 9`, etc. Funciona. Você dá uma volta nela, é bloqueado pelas paredes, sente que finalmente *tem* terreno. Joga três partidas. Na quarta, lembra exatamente onde a ilha está, qual canto contornar, qual rota o `o` vai querer cobrir. A surpresa virou rotina. A rotina virou tédio.

A solução é gerar mapas aleatoriamente — uma ilha aqui, duas ali, formato e quantidade variados a cada partida. Você abre o editor pensando em *quão simples é*: sorteia coordenadas, marca como ilha, fim. Cinco minutos depois, você gerou um mapa onde o jogador inicia *dentro* de uma ilha, três outros mapas onde o inimigo está cercado por paredes em U sem saída, e um mapa esteticamente perfeito que parece um diagrama de Venn arquitetônico mas onde nada se mexe porque os dois pontos estão em componentes desconexas.

A descoberta da semana é uma frase em três versões:

- Iniciante: "aleatório é fácil".
- Intermediário: "aleatório-que-parece-bom é difícil".
- Veterano: "aleatório-com-restrições é um problema clássico de busca".

Vamos resolver o problema clássico de busca.

## O problema

Você quer gerar, a cada partida, um mapa que satisfaça simultaneamente:

1. **Forma reconhecível.** As ilhas são retângulos coerentes, não pixels avulsos espalhados. (Se o jogador olha pra tela e vê "ruído", você falhou na estética.)
2. **Variedade.** Tamanhos e proporções diferentes — uma ilha 2×2, outra 1×2, outra 2×1. Quebra a monotonia visual.
3. **Posicionamento válido.** Tudo dentro das bordas, com folga.
4. **Não-conflito com personagens.** Nenhuma ilha cobre a célula inicial do jogador nem a do inimigo.
5. **Folga mínima entre ilhas.** Pelo menos uma célula livre entre quaisquer duas paredes — senão você está construindo um corredor de uma célula, e o jogador não consegue passar.
6. **Conectividade global.** Jogador e inimigo estão na mesma componente conexa do grafo de células livres. Sem isso, o jogo termina antes de começar.

Cinco dessas restrições são *locais* (você decide olhando pra uma ilha de cada vez). Uma é *global* (depende do mapa todo). A diferença vai mudar o algoritmo.

## Diagnóstico

### Sample-and-reject: o algoritmo que sempre cabe

Pra problemas de "gerar algo aleatório que satisfaz N restrições", o padrão de partida é uma técnica antiga, encontrada em todo livro de algoritmos com nome diferente: *sample-and-reject*, *rejection sampling*, *generate-and-test*. A ideia é sempre a mesma:

```
gere um candidato aleatório
se o candidato viola alguma restrição:
    descarte e gere outro
senão:
    aceite
limite o número de tentativas pra não rodar pra sempre
```

Vai funcionar bem quando a *taxa de aceitação* for razoável (digamos, >10%). Vai ser brutal se quase todo candidato for ruim. No nosso caso, a taxa é alta — o espaço de 800 células é grande, e poucas ilhas pequenas raramente conflitam.

A estrutura do nosso gerador vai ser duas camadas de sample-and-reject aninhadas:

- **Camada interna:** posicionar uma ilha. Sortear forma e posição. Se viola restrições locais (1-5), retry. Se passa, marca no `BLOCK`.
- **Camada externa:** gerar o mapa todo. Posicionar todas as ilhas. Validar restrição global (6) com BFS. Se falhar, descartar tudo e recomeçar.

O motivo de separar em duas camadas é econômico: validação local é barata (uns ifs), validação global é cara (BFS sobre 800 células). Você quer **rejeitar cedo** com a barata, e só pagar a cara quando os candidatos sobreviverem.

> Reject early, validate late. Quando você tem restrições baratas e caras misturadas, ordene-as por custo crescente.

### A camada interna: posicionar uma ilha

Você sorteia uma forma (entre 4: 1×1, 2×1, 1×2, 2×2) e uma posição `(ox, oy)`. Depois checa, pra cada célula da ilha *e suas vizinhas imediatas* (folga de 1):

- Está dentro da arena? (1)
- Coincide com posição do jogador ou inimigo? (4)
- Coincide com alguma ilha já posicionada? (5)

Se nenhuma falha, marca todas as células da ilha (sem a folga, claro) no `BLOCK`. Se alguma falha, faz `continue` no loop e tenta outra.

Note a diferença sutil: a *folga* é checada (você não quer ilhas grudadas), mas só as células *internas* da ilha são marcadas. A célula da folga continua livre — ela é o corredor entre ilhas.

```bash
local conflict=0
for ((dy=-1; dy<=sh; dy++)); do        # itera incluindo folga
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
    for ((dy=0; dy<sh; dy++)); do      # marca só células internas
        for ((dx=0; dx<sw; dx++)); do
            local i=$(((oy+dy) * W + (ox+dx)))
            BLOCK[$i]=1
        done
    done
fi
```

O `break 2` sai dos dois loops aninhados de uma vez — bash entende. Pequena conveniência da linguagem.

### A camada externa: validar com BFS

Posicionou todas as ilhas. Falta saber se o jogador consegue alcançar o inimigo (ou vice-versa, é simétrico). A pergunta é "esses dois pontos estão na mesma componente conexa do grafo de células livres?". A ferramenta clássica: **BFS** — *breadth-first search*.

A versão de BFS que você precisa pra *só* checar conectividade é mais simples que a versão completa que vai fazer pathfinding (capítulo 10). Você não precisa reconstruir caminho; só precisa visitar o grafo a partir do ponto de origem e descobrir se o destino aparece.

Pra um grid em índice linear, o esqueleto é:

```bash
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
        # ... outras 3 direções idênticas ...
    done
    return 1
}
```

Três coisas merecem destaque:

- **`queue` cresce, mas nunca encolhe.** Em vez de remover o primeiro elemento (operação O(n) em arrays bash), incrementamos um *head* e ignoramos o que ficou pra trás. É O(1) por dequeue. Sem essa técnica, BFS sobre 800 nós em bash levaria minutos.
- **`visited` é um array indexado linear, indexado pelo idx da célula.** Mesmo princípio do `BLOCK`. Lookup O(1) sem hash. Existência testada com `${visited[$nidx]+x}`.
- **Vizinhança com `idx ± 1` e `idx ± W`.** Aqui você colhe o que plantou no capítulo 8: o índice linear *é* o nome do nó no grafo, e os vizinhos são aritmética simples. Em representação 2D `(x, y)`, você teria que reconstruir a chave; aqui você só soma.

Custo: BFS visita cada célula no máximo uma vez, então pior caso é O(W × H) = 800 operações. Em bash, isso fica entre 10 e 30 ms — caro pra rodar 60 vezes por segundo, irrelevante pra rodar uma vez no setup.

### O loop externo: até passar ou desistir

```bash
gen_arena() {
    local tries=0
    while (( tries < 20 )); do
        place_islands
        if reachable $ex $ey $px $py; then return 0; fi
        tries=$((tries+1))
    done
    BLOCK=()                            # fallback: arena vazia
}
```

Vinte tentativas é generoso. Na prática, com ilhas pequenas e arena grande, a primeira costuma passar. O `BLOCK=()` no fim é um *fallback de robustez*: se 20 tentativas falharam, em vez de travar, abre mão das ilhas e roda sem. O jogador não percebe falha — só uma partida sem obstáculos. Você prefere "modo degradado" a "freeze".

Esse padrão de fallback é quase tão importante quanto a geração em si. Em qualquer sistema com retentativa, sempre defina o que acontece quando todas as tentativas falham. "Trava" é uma escolha; "rodar diferente" é outra. As duas são legítimas, mas a *omissão da escolha* é o bug.

## A solução

A função `gen_arena` substitui o `set_block` hardcoded do capítulo 8:

```bash
N_ISLANDS_MIN=4
N_ISLANDS_MAX=6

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
        # ... validação local + aplicação como discutido ...
    done
}
```

E o setup chama `gen_arena` antes do `draw_islands`:

```bash
gen_arena
draw_arena
draw_islands
put_cell $px $py '#'
put_cell $ex $ey 'o'
```

Roda. Cada partida tem um layout diferente. Você se aproxima de uma ilha; é bloqueado. Tenta o outro lado; passa. O `o`... vai direto na sua direção. *Para na ilha.* Ali fica, balançando entre tentativas inúteis, frustrado pela própria lógica heurística, enquanto você dá uma volta pelo lado e vai pra o canto oposto, em segurança.

A heurística do eixo dominante (capítulo 5) acabou de **quebrar**. Ela escolhe o eixo de maior delta, tenta mover, é bloqueada, fica no mesmo lugar, e *no próximo tick faz a mesma escolha de novo*. As ilhas viraram esconderijo grátis. O jogo virou trivial.

Você acabou de chegar exatamente no caso de quebra previsto no fim do capítulo 5. Não é bug; é feature pedagógica. O que vem agora? BFS na IA. Capítulo 10.

## A lição

A lição grande é sobre **a forma de problemas com restrições aleatórias**:

> **A maioria das gerações procedurais interessantes é uma iteração de sample-and-reject estruturada em camadas. Restrições locais cheap, restrições globais expensive — ordene por custo, valide cedo o barato.**

Esse padrão aparece em quantidade quase embaraçosa de domínios:

- **Spawn de inimigos em jogos:** sortear posição, rejeitar se muito perto do jogador (local), rejeitar se em zona "segura" do mapa (global).
- **Geração de senhas com requisitos:** sortear caracteres, rejeitar se não tem maiúscula/número/símbolo (local), rejeitar se está em dicionário comum (global custoso).
- **Constraint Satisfaction Problems:** backtracking é sample-and-reject com memória. *Sudoku solver* é um.
- **Layout de UI dinâmico:** posicionar widgets aleatoriamente, rejeitar overlap (local), rejeitar se quebra hierarquia visual (global).
- **Data augmentation em ML:** transformar imagem aleatoriamente, rejeitar se fica fora de distribuição (local), rejeitar se quebra label (global).
- **Floorplan generation em arquitetura algorítmica:** mesmo padrão.

A versão genérica que vale guardar:

> **"Aleatório que parece bom" é uma propriedade que você impõe, não uma propriedade que emerge do `random`.**

A segunda lição é prática:

> **Sempre defina o fallback explícito quando todas as tentativas falham.** Trava, modo degradado, mensagem de erro, ou alguma combinação — mas nunca "comportamento indefinido após `N` tentativas". A omissão é o bug.

E a terceira, sobre BFS:

> **Use índice linear pra grafos em grid, e use *head index* em vez de remoção do array pra a fila.** Os dois truques aplicam-se imediatamente em qualquer projeto onde você precise de busca em grade — game, GIS, processamento de imagem, simulação celular.

## Exercícios

1. **Mais formas.** Adicione ilhas em formato L (3 células em "L"), T (4 em "T"), e + (5 em "+"). Como representar a forma como dado em vez de hardcoded em `case`? (Dica: lista de offsets `(dx, dy)` relativos à origem da ilha.) Qual estrutura representa formas arbitrárias?

2. **Conectividade local.** Em vez de validar conectividade jogador↔inimigo, valide *toda a arena* — todas as células livres devem estar na mesma componente. Isso é mais forte. Vale o custo? Em que situações é necessário (não-jogo, mas tipo simulações de fluido em grade)?

3. **Spawn dinâmico.** A cada 20 segundos da partida, surge uma nova ilha em uma posição aleatória. Onde colocar pra não cair em cima do jogador, do inimigo, ou bloquear o caminho entre os dois? Implemente; descreva o algoritmo. Você acha que isso melhora o jogo ou quebra a estabilidade da estratégia?

---

> Snapshot relevante: `git checkout cap-10` consolida os capítulos 7-10. Esse capítulo cobre geração procedural com sample-and-reject em duas camadas, BFS de conectividade pra validação global, fallback robusto.
