# Capítulo 6 — Quando colidem

> "A colisão é o instante. Tudo depende de você estar olhando na hora certa."

## A cena

Você terminou o capítulo passado com um sentimento misto: o `o` te perseguia, te alcançava, e *encostava em você*. E aí... nada. Você continuava andando, ele continuava te seguindo, os dois sobrepostos no mesmo lugar, enquanto a tela mostrava só o `o` (porque o último a desenhar foi ele). Visualmente, era como se o jogador tivesse sumido. Logicamente, a partida não tinha acabado.

A detecção de colisão é a parte mais simples e mais sutil de qualquer jogo. Simples porque a condição cabe em uma linha: `px == ex && py == ey`. Sutil porque colocar essa linha *no lugar errado do loop* faz você perder colisões reais e acreditar em colisões que nunca aconteceram.

Esse capítulo é sobre **timing**: onde, no loop, você pergunta "encostaram?" — e por que perguntar uma vez não basta.

## O problema

A condição que importa não muda: se as duas entidades estão na mesma célula, o jogo acabou. O que muda é *quando* você verifica.

Pense num tick com a ordem que você definiu no capítulo anterior:

```
1. Lê input
2. Move jogador
3. Move inimigo (a cada N ticks)
4. Sleep
```

Você poderia checar colisão no fim do tick (passo 4 ou logo antes). Funciona pra a maioria dos casos. Mas tem dois cenários patológicos onde essa abordagem mente:

- **Colisão "atravessada".** Jogador em (5,10), inimigo em (6,10). Player aperta D, vai pra (6,10) — agora os dois estão sobrepostos. Em seguida, o inimigo move (heurística manda ir pra esquerda) e vai pra (5,10). No fim do tick, ambos em células diferentes. *A colisão aconteceu no meio*, e a checagem no fim não viu.
- **Colisão criada pelo inimigo.** Jogador em (5,10), inimigo em (6,10). Player aperta W (vai pra (5,9)). Inimigo move (vai pra (5,10)). Sem colisão. Tudo bem. Mas no tick seguinte, player aperta D — e a checagem só roda no fim. Antes de chegar lá, inimigo já moveu de novo pra (6,10), e a colisão criada *pelo movimento do inimigo* no meio do tick foi perdida.

A solução é não perguntar uma vez. **Perguntar depois de cada movimento.**

## Diagnóstico

### Colisão é uma transição de estado, não um estado

A primeira intuição é: "colisão é uma propriedade do estado — `posição_a == posição_b`". Verdade técnica. Mas em jogos com movimento discreto, o que você quer detectar não é o estado "estão na mesma célula" — é a *transição* "passaram a estar na mesma célula".

A diferença entre as duas é exatamente o problema do swap acima: pode ter havido um instante em que a propriedade era verdadeira sem que algum estado *visível* registrasse ela. Você precisa checar depois de *cada* mudança que pode tornar a propriedade verdadeira.

No nosso loop, há duas mudanças desse tipo: o player se moveu, e o inimigo se moveu. Logo, dois pontos de checagem.

```
1. Lê input
2. Move jogador
3. CHECA COLISÃO ← se verdadeiro: fim de jogo
4. Move inimigo
5. CHECA COLISÃO ← se verdadeiro: fim de jogo
6. Sleep
```

Note que isso ainda não captura o **swap puro** (caso A do problema). Pra capturar swap, você precisa registrar a *posição anterior* do inimigo e checar se o player pulou pra ela enquanto o inimigo pulou pra a do player. É um detalhe que a maioria dos jogos ignora — em movimento contínuo (com física), o swap é fisicamente impossível; em movimento discreto rápido, é raro o suficiente pra não compensar a complexidade. Vamos ignorar também, por enquanto. (O exercício 1 aborda o caso pra quem quiser cobrir.)

### Sair do loop sem deixar lixo

Quando colisão acontece, o jogo acaba. Como você termina o programa de bash de forma limpa?

A tentação é setar uma flag (`game_over=1`) e checar no `while`. Funciona, mas obriga a passar por todo o resto do tick (sleep, render) antes de sair. Você quer sair *imediatamente*. A maneira correta é `exit 0` direto.

```bash
end_lose() {
    put_cell "$px" "$py" 'X'                       # marcador visual
    result="Voce foi pego em $(( SECONDS - start_secs ))s."
    sleep 0.4                                       # frame de derrota
    exit 0
}
```

Três detalhes:

- **`exit 0`, não `exit 1`.** A colisão é o desfecho esperado de um jogo de fuga. Você perdeu, mas o programa rodou como devia. Convenção Unix: 0 é "rodou ok", >0 é "deu pau".
- **`sleep 0.4` antes do `exit`.** Pra dar tempo do jogador *ver* o `X` antes do programa sair e o terminal voltar à vida normal. Sem isso, a colisão é invisível: a tela limpa antes do olho registrar. Frame de derrota é detalhe de game feel.
- **`result` é variável global.** Setada antes do `exit`, lida pelo `cleanup` registrado no `trap EXIT`. Esse é o *padrão de comunicação fora-do-loop* da bash: variáveis sobrevivem ao loop, e o `trap` é a única coisa que vai rodar entre o `exit` e o terminal voltar.

E o `cleanup` (do capítulo 1, agora ganhando responsabilidade adicional):

```bash
cleanup() {
    stty "$STTY_BACKUP" 2>/dev/null
    printf '\033[?25h\033[0m'
    printf '\033[%d;1H' $((H+5))           # cursor pra fora da arena
    [[ -n "$result" ]] && echo "$result"
}
```

A nova linha é a última: se `result` foi setada, imprime depois de restaurar tudo. Você fez o terminal voltar ao normal, posicionou o cursor abaixo da arena, e *aí* mostrou a mensagem. O usuário fica com o último estado do jogo na tela e a mensagem em texto normal logo abaixo. É um detalhe nada glamouroso e que separa um programa que parece profissional de um que não parece.

### A vitória existe (e tem o mesmo padrão)

Você fez derrota. Vitória é simétrica — só o critério muda. No nosso jogo, vitória é "sobreviveu DURATION segundos". Onde checar?

```bash
if (( SECONDS - start_secs >= DURATION )); then
    result="Vitoria! Voce sobreviveu ${DURATION}s."
    sleep 0.5
    exit 0
}
```

Essa checagem vai *no fim do tick*, depois das duas checagens de colisão. Por quê? Porque a vitória é uma condição que depende do *tempo*, não de eventos. Tempo passou? Se sim, ganhou. Se não, segue. Não importa quando exatamente checar dentro do tick — só que aconteça pelo menos uma vez por tick. No fim, é o ponto natural.

Note também que a vitória não tem prioridade sobre a derrota. Se o último tick antes do tempo estourar termina em colisão, você perdeu — e a colisão acontece *antes* na ordem do loop. Se a ordem fosse invertida, um jogador agarrado no último segundo ganharia em vez de perder. Detalhe sutil que parece justo dos dois lados; o jeito mais defensável é "colisão sempre vence" porque ela representa um evento, e o tempo é só um contador.

## A solução

O loop completo, com tudo:

```bash
ENEMY_COOLDOWN=2
DURATION=60
tick_count=0
start_secs=$SECONDS

while true; do
    read_input
    move_player
    (( px == ex && py == ey )) && end_lose

    if (( tick_count % ENEMY_COOLDOWN == 0 )); then
        move_enemy
        (( px == ex && py == ey )) && end_lose
    fi

    if (( SECONDS - start_secs >= DURATION )); then
        result="Vitoria! Voce sobreviveu ${DURATION}s."
        sleep 0.5
        exit 0
    fi

    tick_count=$((tick_count + 1))
    sleep "$TICK"
done
```

Três coisas merecem atenção:

- **As duas checagens são `&& end_lose` em uma linha.** O operador `&&` em bash, fora de `[[ ]]`, é "execute o segundo se o primeiro tiver sucesso (exit 0)". `(( expr ))` retorna sucesso se `expr` for não-zero (verdade), e falha se for zero (falso). Então `(( px == ex && py == ey )) && end_lose` lê literalmente como "se as posições baterem, encerre por derrota".
- **`SECONDS` é built-in.** Bash mantém um contador de segundos desde que o shell começou. Em vez de fork pra `date +%s` toda iteração, você usa `SECONDS - start_secs`. Vai pagar a otimização real disso no capítulo 7, mas a escolha já é melhor aqui.
- **Vitória só dispara depois das duas checagens de colisão.** Se um tick tem ambos "tempo expirou" e "encostaram", quem ganha é a colisão, porque ela aparece primeiro no fluxo. Você poderia inverter — discussão acima.

Rode. Tente fugir. Se conseguir aguentar 60 segundos, parabéns. Se não conseguir, vai ver `X` por ~400 ms e a mensagem aparece abaixo da arena, com o terminal já em modo normal. Você fechou o loop completo de jogo: começo, meio, fim, desfecho.

## A lição

A lição grande desse capítulo é sobre **invariantes em máquinas de estado**.

Quando você modela um jogo (ou qualquer sistema com estado mutável), há propriedades que devem ser sempre verdadeiras (invariantes) ou que disparam ações quando ficam verdadeiras (eventos). O reflexo natural é checar invariantes "no fim", "antes do commit", "antes do render". E quase sempre é tarde demais.

> **Cheque invariantes depois de cada transição que possa quebrá-los, não depois de todas as transições juntas.**

Esse princípio aparece em camadas que não parecem relacionadas:

- **Bancos de dados:** triggers `AFTER UPDATE` rodam por linha alterada, não no `COMMIT`. É exatamente isso. Se você espera o commit pra checar consistência, perdeu o instante em que ela quebrou.
- **Sistemas reativos:** validação ocorre na transição (`onChange`, `onSubmit`, `useEffect` com dependência), não no estado final. Parar a má transição é mais barato do que detectar a má consequência depois.
- **Testes:** assertions depois de cada operação relevante, não apenas no `expect` final. Falhar cedo dá mensagem útil; falhar tarde dá rastro perdido.
- **Sistemas distribuídos:** cada operação atomicamente verifica precondições. A versão sem isso é "lost update" — o equivalente do swap silencioso aqui.

A versão prática pro nosso jogo é: você tem dois pontos onde a posição relativa muda, então são dois pontos onde você checa colisão. Generalize: liste as transições que podem quebrar uma invariante e cheque uma vez por transição. Não centralize.

A versão desse princípio que vai te salvar futuramente é: quando algo "deveria estar certo" mas não está, *ache em qual transição aconteceu*, não onde foi descoberto. Bug não é onde a flecha caiu; é onde a flecha foi atirada.

## Exercícios

1. **Detectar swap.** Implemente detecção do caso "trocaram de células sem nunca compartilhar". Dica: registre `ex_old, ey_old` antes de mover o inimigo e cheque se `(px == ex_old && py == ey_old) && (ex == px_old && ey == py_old)`, onde `px_old, py_old` foi salvo antes de mover o jogador. Esse caso é raro? Joga, tenta provocar o swap manualmente. Quão fácil é?

2. **Vitória parcial.** Em vez de só "ganhou após 60s", adicione um sistema de pontos: cada segundo sobrevivido vale 10, cada vez que o `o` chega adjacente (Manhattan distance == 1) sem encostar vale +50. Onde checar a adjacência? Lembre da lição.

3. **Animação de derrota.** Em vez de só `X` parado por 400 ms, faça `X` piscar 3 vezes (alternando `X` e ` `) antes do `exit 0`. Isso cabe dentro de `end_lose`. Qual é a duração total da animação, e ela atrapalha algum outro timing do jogo? Pense.

---

> Snapshot relevante: `git checkout cap-06` — fim do jogo básico, marco real do desenvolvimento. Cobertura: detecção de colisão em dois pontos do tick, vitória por tempo, e o padrão `result + trap EXIT` pra mensagem final.
