# Capítulo 8 — Mapas como dados

> "Quando o mapa for dado, você pode gerá-lo, validá-lo, salvá-lo, contornar bugs nele. Quando for código, você só consegue olhar pra ele em silêncio."

## A cena

O jogo do capítulo passado é fluido. Você foge, ele persegue, encosta, perdeu. Mas a arena é um quadrilátero vazio: 40 colunas, 20 linhas, ar livre nos 800 buracos do meio. Toda partida tem o mesmo formato: você corre em diagonal, faz curvas em U pra confundir, eventualmente é encurralado num canto. Repetiu três partidas, viu tudo o que tinha pra ver.

A próxima ideia óbvia é colocar **obstáculos** — paredes, ilhas, blocos que partem o espaço em corredores e dão margem pra estratégia. A pergunta de implementação é a primeira que aparece, e é mais fundamental do que parece:

> Como o mapa *existe* na memória do jogo?

A resposta vai amarrar tudo o que vem depois. Geração procedural (capítulo 9) escreve nesse mapa. BFS (capítulo 10) lê dele. Render desenha em cima. Validação roda contra ele. Todo o resto do livro depende dessa decisão.

## O problema

Você pode imaginar uma ilha como duas coisas:

- **Um pedaço de código.** "Se `x` está entre 10 e 15 e `y` entre 5 e 7, é parede." Funciona uma vez, vira spaghetti na segunda.
- **Um pedaço de dado.** "A célula `(12, 6)` está marcada como ilha." Pesquisa no dado responde a pergunta.

A segunda é o caminho. Mas ela esconde a próxima escolha: **que estrutura de dados** representa "a célula `(12, 6)` está marcada"?

Existem cinco opções razoáveis em bash. Cada uma tem seu charme e seu preço. A escolha errada vai te morder no capítulo 10.

## Diagnóstico

### As cinco representações possíveis

| # | Representação                       | Acesso     | Memória   | Cabe pra... |
|--:|-------------------------------------|------------|-----------|-------------|
| 1 | Array unidimensional indexado linear | O(1)       | denso     | Grids fixos, BFS, render por iteração |
| 2 | Array associativo `["x,y"]=1`       | O(1) hash  | esparso   | Mapas muito esparsos, chaves não-numéricas |
| 3 | String com `W*H` chars              | O(1) substring | denso | Serialização, snapshots, comparação |
| 4 | Lista de coordenadas das paredes    | O(N) linear| muito esparso | Pouquíssimas paredes, iteração frequente |
| 5 | Array bidimensional `${MAP[y][x]}`   | — não existe nativo em bash | — | — |

A opção 5 não existe — bash não tem array de arrays nativo. Você simula com nomes (`MAP_5_3`) ou com strings ("indexed name reference"), e perde tudo o que esse capítulo está prometendo.

A 4 (lista) é tentadora pelo "esparso". Falha quando você precisa testar `é parede em (x,y)?` muitas vezes — vira O(N). E você vai testar muitas vezes (BFS chama 4× por nó visitado). Não compensa.

A 3 (string) é elegante e o que linguagens funcionais fariam. Em bash, `${STR:idx:1}` é O(1) e você compara com `'@'` direto. *Quase* perfeita. O problema: alterar uma posição é caro — `STR="${STR:0:idx}@${STR:idx+1}"` reconstrói a string inteira. Bom pra estado imutável, ruim pra mapa que você vai escrever em iteração de geração.

A 2 (associativo) é a primeira que funciona bem. Chave `"x,y"`, valor 1. Mas chaves de string em bash têm overhead de hash; no benchmark do capítulo 7, você sente. Pra BFS rodando 800 vezes, quase 30 ms só de hash. Caro.

A 1 (array indexado linear) é a vencedora. Vou explicar por quê.

### Índice linear: a ideia central

Você representa um grid `W × H` num array unidimensional `BLOCK` com `W*H` posições, mapeando coordenadas pela conta:

```
idx = y * W + x
```

A conta inversa, quando você precisa voltar:

```
x = idx % W
y = idx / W
```

Nada disso é genial; é álgebra de ensino médio. Mas a consequência é poderosa: cada célula tem um **inteiro único** que a identifica, e esse inteiro tem propriedades:

- **Vizinhos diretos** estão a `idx±1` (horizontal) e `idx±W` (vertical). BFS adora isso.
- **Iteração ordenada** é só `for ((i=0; i<W*H; i++))`. Você visita o grid linha por linha sem aninhar loops.
- **Comparação** é trivial: `i == j` é o mesmo que `(x1,y1) == (x2,y2)`, mas com um número em vez de dois.
- **Hash de posição** já é o próprio número. Pra fila de BFS, você empilha o inteiro direto, sem string.

Em arena 40×20, você tem 800 índices, de 0 a 799. Cada um é uma célula. O mapa é um array de 800 elementos.

### Esparso ou denso?

Decidida a representação (array indexado linear), falta uma escolha sutil: você grava em todas as posições, ou só nas que importam?

- **Denso:** `BLOCK[i] = 0` ou `1` pra todas as 800 posições.
- **Esparso:** `BLOCK[i] = 1` só onde tem ilha; resto fica *unset*.

Os dois funcionam. A diferença está em *como você consulta*:

```bash
# Denso
[[ "${BLOCK[$i]}" == "1" ]]

# Esparso
[[ -n "${BLOCK[$i]+x}" ]]
```

`${VAR[$i]+x}` retorna `"x"` se a posição foi setada (com qualquer valor) e `""` se nunca foi tocada. É o jeito idiomático de testar "existe?" em bash sem confundir com "tem valor falso?".

Pro nosso jogo, **esparso** é melhor. Razão prática: na geração (capítulo 9), você quer começar com mapa vazio, e `BLOCK=()` te dá isso de graça. Em representação densa você teria que zerar 800 posições, e cada zero é uma escrita em array — desperdício.

### A função `is_block`

Toda a abstração colapsa numa função:

```bash
is_block() {
    local i=$(($2 * W + $1))
    [[ -n "${BLOCK[$i]+x}" ]]
}
```

Retorna sucesso (exit 0) se a célula `(x, y)` é parede, falha (exit 1) caso contrário. Você usa em qualquer lugar do código:

```bash
is_block $nx $ny && return        # bloqueia movimento
if ! is_block $px $py; then ...   # afirma que não é parede
```

Sem `is_block`, esse teste apareceria em umas dez funções, cada uma duplicando o cálculo de `idx`. Centralize.

### Render pelo dado

Pra desenhar as ilhas na tela inicial, agora basta varrer:

```bash
draw_islands() {
    local x y i
    for ((y=0; y<H; y++)); do
        for ((x=0; x<W; x++)); do
            i=$((y * W + x))
            [[ -n "${BLOCK[$i]+x}" ]] && put_cell $x $y '@'
        done
    done
}
```

Isso roda *uma vez*, no setup, depois do `draw_arena`. Como ilhas não se movem nem desaparecem (jogador e inimigo não pisam nelas), o render incremental do capítulo 3 continua funcionando — você nunca precisa redesenhar uma ilha depois da inicialização. Se isso fosse um sandbox onde o jogador escava blocos, a história seria outra; aqui não é, e você ganha simplicidade.

## A solução

A interface mínima fica em quatro funções:

```bash
declare -a BLOCK              # mapa esparso, índice linear

# Inicializar / reinicializar
clear_block() { BLOCK=(); }

# Marcar célula como bloqueada
set_block() {
    local i=$(($2 * W + $1))
    BLOCK[$i]=1
}

# Testar se célula está bloqueada
is_block() {
    local i=$(($2 * W + $1))
    [[ -n "${BLOCK[$i]+x}" ]]
}

# Desenhar todas as ilhas (uma vez no setup)
draw_islands() {
    local x y i
    for ((y=0; y<H; y++)); do
        for ((x=0; x<W; x++)); do
            i=$((y * W + x))
            [[ -n "${BLOCK[$i]+x}" ]] && put_cell $x $y '@'
        done
    done
}
```

Quatro funções, vinte linhas. Esse é o substrato do mapa — toda a lógica de obstáculo, geração e pathfinding vai operar sobre `BLOCK` através dessa interface.

Plugando no `move_player` do capítulo 4:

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
    (( nx < 0 || nx >= W || ny < 0 || ny >= H )) && return
    is_block $nx $ny && return                           # ← linha nova
    put_cell $px $py ' '
    px=$nx; py=$ny
    put_cell $px $py '#'
}
```

Uma linha. A invariante "jogador não atravessa parede" entra no código sem perturbar nada do que veio antes.

E pra testar tudo isso *sem* o gerador procedural pronto, você pode hardcodar uma ilha:

```bash
# No setup, antes do loop
set_block 15 8
set_block 15 9
set_block 15 10
set_block 16 8
set_block 16 9
set_block 16 10
draw_islands
```

Roda. A ilha aparece. Você anda em torno. O jogador é bloqueado. Ainda não tem geração nem BFS, mas a infra está em pé.

## A lição

A lição grande desse capítulo já apareceu na epígrafe, vou repetir com formalidade:

> **Quando o mundo é dado, você pode gerá-lo, validá-lo, salvá-lo, mockar nos testes e ler de arquivo. Quando o mundo é código, você só pode encarar.**

O reflexo programador é resolver tudo com `if`. Funciona até o número de casos crescer. Aí a "lógica" vira tabela de verdade espalhada por sete arquivos, e cada mudança pequena é uma caça ao tesouro. A maneira de evitar isso é separar **a estrutura** (`BLOCK`, indexado linear, esparso) **da operação** (geração, render, BFS, colisão).

Esse é o mesmo princípio que aparece em uma porção de outros lugares:

- **Roteamento:** rotas como dado em uma route table, não como `if path.startswith(...)`.
- **Configuração:** YAML/JSON externo, não constantes em código.
- **Máquinas de estado:** tabela de transições, não `if state == X && event == Y`.
- **Validação de formulários:** lista declarativa de regras, não validação espalhada nos handlers.
- **Permissões:** matriz de role × resource, não `if user.is_admin || user.has_perm(...)`.

A versão que vai te servir pelo resto da carreira é mais profunda:

> **Toda lógica que pode ser expressa como dado, eventualmente vai querer ser dado.** Você pode adiar essa transição (e às vezes deve), mas vale identificar quando ela está chegando — e não confundir "código simples" com "código merecedor de ficar como código".

A segunda lição, técnica, é menor mas vai te poupar bug:

> **Em bash, use `${VAR[$i]+x}` pra testar existência, não `${VAR[$i]}`.** A diferença é a que separa "não foi setado" de "foi setado com valor vazio". Em mapa esparso, isso importa.

## Exercícios

1. **Mapa de gradiente.** Em vez de `BLOCK[i] = 1` (presença binária), guarde uma "altura" — `BLOCK[i] = N`, onde N é distância (em células) até a parede mais próxima. Como você popularia esse array, dado um mapa já gerado? (Dica: BFS reverso a partir das paredes.) Você não vai usar isso no jogo agora, mas é a base de campos de potencial em IA.

2. **Serialização.** Escreva uma função `dump_map` que imprime o mapa como W×H caracteres (`.` pra livre, `@` pra parede), uma linha por linha, em uma única string. Útil pra debug e pra savegame. Faça também `load_map` que lê do mesmo formato. Como você lida com a borda?

3. **Densidade vs esparsidade.** Faça duas versões da função `is_block`: uma com array denso (zera todas as 800 posições no setup), outra esparsa (a do capítulo). Cronometre BFS sobre as duas em mapas idênticos. Você espera diferença? Mede e justifica o resultado — a teoria pode mentir aqui.

---

> Snapshot relevante: `git checkout cap-10` consolida os capítulos 7-10. Esse capítulo cobre a representação do mapa como array indexado linear esparso, com `is_block`/`set_block`/`draw_islands`.
