# Capítulo 7 — Performance: o primeiro grande puzzle

> "Não há otimização sem medição. E quando você mede, descobre que o gargalo está no lugar que você jurou que não estaria."

## A cena

O jogo do capítulo 6 está, no papel, completo. Você foge, ele persegue, encostou perdeu, sobreviveu ganhou. Funciona. Você passa pra alguém testar. Cinco segundos depois, vem a sentença:

> "Os comandos WASD estão lentos."

Você protesta — mentalmente, porque é educado. *Lentos como?* O tick é 50 ms. Latência média deveria ser 25 ms. Está dentro do limiar do "imperceptível pra reflexos rápidos". A matemática diz que está bom. Mas a pessoa que jogou 30 segundos sem viés diz que está ruim. Quem vence essa briga?

A pessoa. Sempre a pessoa. Sua matemática estava certa em um modelo que ignorava custos reais. Hora de descobrir quais.

## O problema

Você acredita que o tick dura 50 ms porque o `sleep "$TICK"` no fim do loop fala 50. O que você esqueceu de contar é: o restante do tick também consome tempo. E *quanto* tempo, exatamente, você não sabe — porque nunca mediu.

A pergunta concreta vira: **quanto tempo de verdade dura cada tick?** E, por consequência: onde está o gargalo?

A resposta vai vir de duas fontes:

1. **Medição direta** com `EPOCHREALTIME` (bash 5+).
2. **Análise do que cada operação faz por baixo** — em particular, distinguir *builtin* de *externo* (com fork).

Quando você tiver os dois números, vai descobrir que está pagando ~30 ms por tick em fork. O tick efetivo passa de 50 pra 80, e a sensação de "lento" tem explicação física.

## Diagnóstico

### `EPOCHREALTIME`: o relógio que importa

Bash 5 introduziu `EPOCHREALTIME`, uma variável built-in que retorna o instante atual em segundos com microssegundos:

```bash
$ echo $EPOCHREALTIME
1747325642.123456
```

A diferença entre dois desses te dá uma medida confiável de duração, *sem fork*. Isso é importante. Se você usar `date +%s.%N` pra a mesma coisa, está chamando o `date` (binário externo) e o próprio fork dele falsifica a medida. Pra perfilar bash, sempre use `EPOCHREALTIME`. Anote.

Bash 4 e mais antigos não têm `EPOCHREALTIME`. Soluções: usar `printf '%(%s)T\n' -1` pra precisão de segundo (não basta), ou aceitar fork em troca da medição. Se você está num bash 4, o exercício 3 cobre isso.

A mecânica de medir um trecho:

```bash
t0=$EPOCHREALTIME
# ... trecho ...
t1=$EPOCHREALTIME
elapsed_ms=$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.2f", (b-a)*1000}')
```

Bash não faz aritmética de ponto flutuante nativa — você usa `awk` (ou `bc`) pra subtrair os dois. Sim, isso forka o `awk`. Ironia que se mede o overhead de fork forkando `awk`. O segredo é fazer essa medida só uma vez por janela e exibir o resultado, não medir todo tick. Profiling sempre tem overhead — você só precisa garantir que o overhead seja menor que o sinal.

### O fork escondido em `tput` e `sleep`

Olha o loop atual:

```bash
while true; do
    read_input
    move_player          # 2× tput cup, 2× printf
    move_enemy           # 2× tput cup, 2× printf
    sleep "$TICK"        # 1× fork pra /usr/bin/sleep
done
```

Cada `tput cup` é uma chamada a `/usr/bin/tput` — fork+exec. Cada `sleep` é uma chamada a `/usr/bin/sleep` — fork+exec. Em Linux moderno, fork+exec custa **~1 a 5 ms** por chamada, dependendo da máquina e do binário. Vamos chutar 3 ms.

A conta:

| Operação            | Forks/tick | Custo (3 ms cada) |
|---------------------|-----------:|------------------:|
| `tput cup` em moves |          4 |              12 ms |
| `sleep $TICK`       |          1 |               3 ms |
| **Total**           |          5 |          **15 ms** |

E isso *sem* contar o tick em que o inimigo move (mais 2 forks de `tput`). Em ticks "completos", o overhead chega a **~21 ms**. Tick base é 50 ms; overhead efetivo ≥ 30%.

**A latência percebida não é mais TICK/2.** É (TICK + overhead) / 2 ≈ 35 ms. Ainda parece pouco no papel, mas o jogador sente o overhead em movimentos rápidos: a tecla WASD apertada cinco vezes seguidas demora 350 ms pra se completar visualmente. O cérebro nota.

### A primeira otimização: ANSI inline em vez de `tput`

`tput cup R C` faz uma única coisa útil: imprimir a sequência ANSI `\033[(R+1);(C+1)H`. Você pode escrever a sequência diretamente, e o `printf` é *builtin* — zero fork.

Antes:

```bash
put_cell() {
    tput cup $(($2 + 1)) $(($1 + 1))
    printf '%s' "$3"
}
```

Depois:

```bash
put_cell() {
    printf '\033[%d;%dH%s' $(($2 + 2)) $(($1 + 2)) "$3"
}
```

Note que mudaram dois detalhes: o `tput cup` é 0-indexed (e o cap. 3 mostrou que precisava `+1` por causa da borda); a sequência ANSI é 1-indexed (precisa `+2`). Você está trocando uma convenção por outra, e o código *parece* mais "mágico" — porque agora você não tem mais a abstração `tput`, só os bytes que ele estava produzindo. A vantagem: zero fork.

Você faz a mesma troca em todo lugar onde `tput` aparecia: `civis` vira `\033[?25l`, `cnorm` vira `\033[?25h`, `sgr0` vira `\033[0m`. Lista pequena, dor pequena.

### A segunda otimização: dormir sem fork

`sleep "$TICK"` é o `sleep` do coreutils. Não tem versão built-in da bash. Como dormir sem fork?

A resposta é um truque conhecido entre quem escreve scripts performáticos: usar `read -t TIMEOUT` em um *file descriptor que nunca terá dados*. O `read` espera o timeout, retorna falso, e tudo é built-in.

A receita:

```bash
SLEEP_FIFO=$(mktemp -u "${TMPDIR:-/tmp}/foge.XXXXXX")
mkfifo "$SLEEP_FIFO"
exec 7<> "$SLEEP_FIFO"             # abre fd 7 pra leitura E escrita
rm "$SLEEP_FIFO"                   # arquivo não precisa existir mais
```

Depois, no lugar de `sleep "$TICK"`:

```bash
read -t "$TICK" -u 7 _ 2>/dev/null || true
```

`read -t TIMEOUT -u 7` lê do fd 7 com timeout. Como ninguém escreve nele, o `read` sempre dá timeout (retornando 1) e dorme exatamente `$TIMEOUT` segundos. Tudo built-in.

Por que abrir em modo `<>` (leitura+escrita)? Porque um FIFO aberto só pra leitura bloqueia até alguém abrir pra escrita. Abrir nos dois modos no mesmo `exec` evita o bloqueio e te dá um descriptor ocioso — exatamente o que você quer.

Por que apagar o arquivo logo? Porque você não precisa dele no filesystem; o fd já está aberto, e `rm` numa entrada de diretório com fds abertos só remove o link — o inode continua. É um padrão Unix antigo, e dá pra usar pra arquivos temporários "anônimos" também.

E o cleanup precisa de mais uma linha:

```bash
cleanup() {
    # ... código anterior ...
    exec 7>&- 2>/dev/null              # fecha fd 7 se estiver aberto
    [[ -n "$SLEEP_FIFO" && -e "$SLEEP_FIFO" ]] && rm -f "$SLEEP_FIFO"
}
```

Robustez paranoica, porque o `mkfifo` pode falhar antes do `rm`, e nesse caso você quer remover na saída.

### A terceira: tick menor + cooldown maior

Com fork eliminado, o tick efetivo passa de ~70 ms pra ~50 ms (volta a bater com o nominal). Você poderia parar aqui. Mas a sensação ainda é "podia ser mais rápido", e agora você tem orçamento. Reduz o tick:

```bash
TICK=0.03
ENEMY_COOLDOWN=4    # mantém velocidade efetiva do inimigo
```

Tick de 30 ms = latência média de 15 ms. Quase imperceptível. Pra balancear, o cooldown do inimigo dobra: ele continua andando ~120 ms por movimento, perto do que era antes (`50ms × 2 = 100ms`, agora `30ms × 4 = 120ms` — leve nerf, aceitável).

Note como uma decisão de performance virou uma decisão de game design. Se você tivesse mantido cooldown 2 com tick 30, o inimigo ficaria 67% mais rápido — *injogável*. A mudança de tick obriga a reajustar todas as constantes que dependiam dele. É a versão concreta de "performance afeta gameplay".

## A solução

O loop final, com tudo aplicado:

```bash
TICK=0.03
ENEMY_COOLDOWN=4

# Setup do FIFO de sleep (uma vez)
SLEEP_FIFO=$(mktemp -u "${TMPDIR:-/tmp}/foge.XXXXXX")
mkfifo "$SLEEP_FIFO"
exec 7<> "$SLEEP_FIFO"
rm "$SLEEP_FIFO"

# put_cell sem tput
put_cell() { printf '\033[%d;%dH%s' $(($2 + 2)) $(($1 + 2)) "$3"; }

while true; do
    read_input
    move_player
    (( px == ex && py == ey )) && end_lose

    if (( tick_count % ENEMY_COOLDOWN == 0 )); then
        move_enemy
        (( px == ex && py == ey )) && end_lose
    fi

    if (( SECONDS - start_secs >= DURATION )); then
        result="Vitoria!"
        sleep 0.5      # esse aqui ainda forka — é uma vez só, tudo bem
        exit 0
    fi

    tick_count=$((tick_count + 1))
    read -t "$TICK" -u 7 _ 2>/dev/null || true
done
```

Joga. O WASD agora *responde*. A diferença é nítida — não nos números (tick 30 ms vs 50 ms é uma ordem de grandeza menor), mas na sensação. O cérebro humano é bom de detectar continuidade; 15 ms de latência média entra na mesma faixa de "instantâneo".

Note que o `sleep 0.5` da vitória ficou. Esse aqui é chamado uma vez por partida — o overhead de fork é desprezível no ciclo de vida do programa. Otimizar isso seria coquetismo. Você só elimina fork onde ele acontece *no hot loop*.

## A lição

Tem três lições nesse capítulo, em ordem crescente de importância.

A primeira é a clássica:

> **Não otimize antes de medir.**

Você só sabe que o gargalo é fork porque mediu. Se você tivesse adivinhado, era 50/50 chutar `tput` vs adivinhar errado.

A segunda é mais sutil:

> **A medida certa muda a percepção, não só o número.**

A latência saiu de "25 ms na conta" pra "35 ms na realidade" pra "15 ms depois de otimizar". Os dois primeiros números são *iguais na conta de teoria*; só a medição revelou que um deles era ficção. E o terceiro foi o que finalmente *casou* com o que o jogador sentiu. Performance não é o número que você imprime — é a sensação que você produz. Imprimir o número errado dá conforto falso.

A terceira é a que custa mais aprender:

> **Quando o usuário diz "está lento", a pergunta não é "será que é mesmo?". É "onde, exatamente, está o atraso que ele percebeu?".**

A pessoa não está medindo seu tick. Ela está medindo o intervalo entre apertar a tecla e ver o resultado, e ela mede com o cérebro. O cérebro tem janela de detecção de ~20 ms pra eventos de input. Tudo acima disso é "lag perceptível". Se o jogador disse "lento", o jogo está com latência percebida acima de 20 ms — você só precisa descobrir onde os ms extras se acumulam.

Esse capítulo é o ponto em que o livro deixa de ser sobre "como faz um jogo" e passa a ser sobre "como você descobre por que ele está ruim". A diferença é a postura: parar de defender o código e começar a interrogar o sistema.

## Exercícios

1. **Mede tu mesmo.** Adicione, dentro do loop, um contador `tick_us` que acumula `(EPOCHREALTIME atual − EPOCHREALTIME do início do tick)` em microssegundos. A cada 100 ticks, imprima a média no HUD. Rode com `tput`, depois com `printf` cru, e compare. Os 12 ms previstos batem com a medida?

2. **Profile por fase.** Subdivide a medida em três: tempo gasto em `read_input`, em `move_player`+`move_enemy`, e em "outros" (inclui sleep). Onde está o tempo? Você esperava? O sleep é "puramente espera" ou tem overhead próprio? Pense no que `read -t` faz por baixo.

3. **Bash 4 fallback.** Se rodar em bash 4, `EPOCHREALTIME` não existe. Como você mediria? Esboce uma função `now_ms` que retorna o instante atual em milissegundos com a melhor precisão disponível. Quais opções existem? Qual é o trade-off de cada uma (precisão vs overhead vs portabilidade)?

---

> Snapshot relevante: `git checkout cap-10` consolida os capítulos 7-10 (performance, mapa, procgen, BFS). A partir do trabalho desse capítulo o jogo é responsivo de verdade — `tput` substituído por ANSI inline, `sleep` substituído por `read -t` em FIFO, tick reduzido pra 30 ms e cooldown ajustado pra manter o equilíbrio.
