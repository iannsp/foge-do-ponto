# Capítulo 2 — Vinte vezes por segundo

> "Um jogo é um programa que esquece o que está fazendo cinquenta vezes por segundo, e mesmo assim parece coerente."

## A cena

No fim do capítulo passado, você tinha um snippet simpático: terminal em modo raw, cursor escondido, um `#` desenhado em algum lugar da tela, e um `read` esperando uma tecla. Era um aperto de mão, não um jogo. Apertar uma tecla, o programa terminava, fim. Não havia *vida*.

A pergunta seguinte era óbvia, e exatamente o tipo de pergunta que parece simples até você tentar responder: **como repetir isso muitas vezes por segundo, sem perder input, sem queimar CPU, e sem deixar o jogo parecendo travado?**

A resposta é uma estrutura que game devs chamam de *game loop* — o coração de qualquer jogo, do Pong até o Cyberpunk. A versão que você vai precisar pra um quadrado num retângulo é praticamente a mesma que rodava nos arcades nos anos 70.

## O problema

Você precisa de quatro coisas, e elas conflitam entre si:

1. **Repetir a lógica continuamente** — pelo menos 20 vezes por segundo, idealmente mais.
2. **Não bloquear esperando input** — se ninguém apertou tecla, o jogo continua rodando (o inimigo se move sozinho).
3. **Não perder input** — se o jogador apertou uma tecla e ela ficou no buffer, você precisa processá-la.
4. **Não queimar CPU à toa** — um loop puro `while true; do done` cozinha o processador sem necessidade.

O conflito: pra não bloquear, você não pode ler de jeito normal. Pra não perder, você tem que ler. Pra não queimar CPU, você tem que dormir. Mas dormir é fork de processo. E enquanto dorme, perde input?

Cada uma dessas perguntas tem resposta. Junte-as e você tem um game loop.

## Diagnóstico

### Tick rate, e por que 50 ms é uma escolha defensável

*Tick* é uma iteração do loop. *Tick rate* é quantos ticks rodam por segundo. Em jogos modernos, é comum separar o tick da lógica do tick do render — a CPU atualiza o mundo a 60 Hz e a GPU desenha a 144 Hz, por exemplo. No nosso caso, o terminal não tem GPU e a tela é minúscula; tick e render são a mesma coisa.

A escolha do intervalo é um trade-off direto entre **responsividade** e **custo de CPU**:

| Intervalo | Hz   | Sensação                              | Custo |
|----------:|-----:|---------------------------------------|-------|
| 16 ms     | 60   | Indistinguível de "instantâneo"       | Alto  |
| 33 ms     | 30   | Console clássico, muito bom           | Médio |
| 50 ms     | 20   | Aceitável, começa a parecer lento     | Baixo |
| 100 ms    | 10   | Travado, "estilo turn-based"          | Mínimo |

Em bash, cada tick tem overhead não-trivial (você vai descobrir no capítulo 7 o quanto). Então comece em 50 ms — 20 Hz — e abaixe se sobrar margem. Se subir cedo demais, vai quebrar a cadência por causa do próprio overhead da bash.

### Latência percebida vs latência real

Existem dois números que parecem o mesmo e não são.

**Latência real** é o tempo entre você apertar a tecla e o sistema operacional entregar o byte ao processo. Tipicamente <1 ms. Você não tem como medir isso facilmente, e na prática não importa.

**Latência percebida** é o tempo entre apertar a tecla e ver o resultado na tela. Aqui mora o sentimento de "lento" ou "rápido". E aqui você tem controle.

Quando o jogador aperta uma tecla, ela vai pro buffer do terminal. O loop só vai *ler* esse buffer no início do próximo tick. Se o tick é 50 ms, no pior caso a tecla espera 50 ms (apertou logo depois do drain anterior); no melhor caso espera ~0 (apertou logo antes do drain). A média é metade do tick:

```
latência média percebida = TICK / 2
```

Um tick de 50 ms te dá latência média de 25 ms. Pra referência, 20 ms é considerado o limiar do "imperceptível" pra reflexos rápidos. Você está na fronteira.

Esse cálculo é otimista. Ele ignora o tempo gasto pra *processar* o tick (update + render). Se o tick demora 30 ms efetivos pra rodar e depois dorme 50 ms, a cadência real vira 80 ms, e a latência média sobe pra 40 ms. No capítulo 7 você vai ver como isso me mordeu — e como medir antes de chutar.

### O segredo do read não-bloqueante

A bash tem várias formas de ler input, e a maioria delas bloqueia. As que importam:

```bash
read k                # bloqueia esperando uma linha
read -n1 k            # bloqueia esperando 1 char
read -rsn1 k          # bloqueia esperando 1 char (silenciado)
read -rsn1 -t 0.05 k  # espera no máximo 50 ms; sai com 1 se nada chegou
```

O `-t TIMEOUT` é o que você quer. Mas tem um detalhe que custa horas de debugging: o terminal tem o seu próprio timeout, controlado pelo `stty`. Por padrão, mesmo em modo raw, o terminal espera por *pelo menos um caractere* (`min 1`). Você precisa relaxar isso:

```bash
stty -echo -icanon min 0 time 0
```

`min 0 time 0` significa "não espera nada — se o buffer estiver vazio, retorna imediatamente". Combinado com `read -t 0.001`, o `read` retorna em ~1 ms se nada chegou.

### Drenando o buffer

Se o jogador apertou WASD muito rápido entre dois ticks, três ou quatro caracteres podem estar no buffer. Se você lê só um por tick, a sensação é de input atrasado: a tecla *foi processada*, mas três ticks depois.

A solução é simples: leia até o buffer esvaziar.

```bash
while read -rsn1 -t 0.001 k; do
    process_key "$k"
done
```

O loop sai quando `read` falha (timeout = nada no buffer). Em uso normal, sai logo na primeira ou segunda iteração. Mas se houver acúmulo, drena tudo.

Decisão de design importante aqui: depois de drenar todas as teclas, qual delas conta como "a direção atual"? Você tem três opções razoáveis.

- **Última tecla vence.** Ignora as anteriores. Faz sentido pra direção de movimento (a última intenção do jogador é a mais recente).
- **Cada tecla move um passo.** Processa todas em sequência. Faz sentido pra ações discretas tipo tiro, mas pra movimento dá ao jogador velocidade infinita por mashing.
- **Primeira tecla vence.** Quase nunca. Citado por completude.

Pro jogo do quadrado, é "última vence". Cada tick = um movimento na direção mais recente.

## A solução

Juntando tudo, o esqueleto do game loop fica assim:

```bash
#!/usr/bin/env bash
set -u

TICK=0.05
last_dir=""

cleanup() {
    stty "$STTY_BACKUP" 2>/dev/null
    printf '\033[?25h'
}

STTY_BACKUP=$(stty -g)
trap cleanup EXIT INT TERM

stty -echo -icanon min 0 time 0
printf '\033[?25l\033[2J'

read_input() {
    local k
    last_dir=""
    while read -rsn1 -t 0.001 k; do
        case "$k" in
            w|W) last_dir=U ;;
            s|S) last_dir=D ;;
            a|A) last_dir=L ;;
            d|D) last_dir=R ;;
            q|Q) exit 0     ;;
        esac
    done
}

update_world() {
    : # nada ainda
}

render_frame() {
    : # nada ainda
}

while true; do
    read_input
    update_world
    render_frame
    sleep "$TICK"
done
```

Esse programa não faz nada visível. Ele lê WASD, ignora, e dorme 50 ms. Quase. Você pode rodar e apertar `q` pra sair — e isso já é uma diferença filosófica importante: ele *está vivo*, escutando. Os capítulos seguintes vão preencher `update_world` e `render_frame`. O esqueleto fica.

Algumas decisões merecem explicação:

- **Função `read_input` reseta `last_dir`** no início. Se você não fizer isso, a direção do tick anterior persiste. Pode parecer útil ("o jogador continua se movendo até apertar outra tecla"), mas vira um problema sutil: o jogador para de apertar e o personagem continua deslizando como se o WASD fosse acelerador. Pro jogo do quadrado, queremos input *discreto*: cada tick é uma intenção fresca.
- **`update_world` e `render_frame` ainda vazios.** Não dói. Funções vazias com `:` (no-op) são o esqueleto do que vem. Você lê o código e entende a estrutura antes de a lógica entrar.
- **`sleep "$TICK"` é provisório.** Vai funcionar. Vai ser o gargalo principal quando você reduzir o tick. Capítulo 7. Por enquanto, pé no chão.
- **`q` chama `exit 0`** direto, em vez de setar uma flag e sair pelo loop. Funciona porque o `trap EXIT` cuida do cleanup. Você vai ver esse padrão repetir: *trap registra, exit dispara*.

## A lição

Game loop é um padrão. Você acabou de implementar a versão mais simples dele, e essa versão funciona em qualquer linguagem com pequenas variações:

```
loop {
    inputs   = drain_input_buffer()
    state    = update(state, inputs, dt)
    frame    = render(state)
    sleep_until_next_tick()
}
```

O nome técnico da variante que você implementou é **fixed timestep com sleep**. Existem outras: *variable timestep* (cada tick mede dt e atualiza proporcional), *fixed update + variable render* (lógica determinística, render no que sobra), *event-driven* (sem loop fixo, cada input dispara). A maioria dos jogos comerciais usa a segunda. Pra um jogo de terminal, fixed timestep com sleep é mais que suficiente.

Mas o aprendizado mais útil daqui não é "como fazer game loop". É outro:

> **Toda escolha de cadência é também uma escolha de prioridade.**

Tick curto = responsivo, caro. Tick longo = econômico, lerdo. Não tem solução mágica que seja simultaneamente os dois — só táticas pra mover a barra (otimizar o que custa, fazer o trabalho na hora certa, dormir entre eventos em vez de a tempo fixo). O game loop é onde essa escolha aparece em forma concreta. Mas o mesmo trade-off aparece em qualquer sistema que polla algo: serviço que checa fila de jobs, watchdog, monitor de log, frontend que faz polling de API. Sempre que você escreve `while true; do ... sleep N; done`, você está fazendo essa escolha — explícita ou não.

Sabendo disso, decidir 50 ms vira uma decisão consciente, não acidental. E quando alguém te pergunta "por que tá lento", você sabe onde olhar.

## Exercícios

1. **Mede tua latência.** Modifique o esqueleto pra usar `EPOCHREALTIME` (bash 5+, formato `segundos.microssegundos`). No `read_input`, capture o tempo logo depois de processar a tecla. No `render_frame`, capture o tempo de novo. Imprima a diferença em ms numa posição fixa da tela. Aperte uma tecla e veja onde ela cai. Discuta: esse número inclui qual parte do delay percebido, e qual exclui?

2. **Tick adaptativo.** O `sleep "$TICK"` no fim do loop sempre dorme TICK, independente de quanto o tick demorou. Se `update_world` ficar pesado, a cadência atrasa. Modifique pra medir o tempo gasto no tick e dormir só `TICK - elapsed`. O que acontece se o tick demorar *mais* que TICK? Trate.

3. **Drain limitado.** Se um pacote de teclas chegar de uma vez (paste, teclado fantasma, gato no laptop), o drain processa todas e atrasa o tick. Modifique pra drenar no máximo N teclas por iteração. Pense: isso faz o jogo *perder* input, ou só *atrasa* o processamento? Em qual caso de uso cada comportamento é desejável?

---

> Snapshot relevante: `git checkout cap-06` consolida os capítulos 1-6. Esse capítulo individualmente cobre o esqueleto do loop, ainda sem nada visível na tela — você o reconstrói olhando pro `foge-do-ponto.sh` em cap-06 e mentalmente removendo as funções de render e movimento.
