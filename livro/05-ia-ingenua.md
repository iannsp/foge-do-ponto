# Capítulo 5 — A IA mais ingênua que existe

> "Inteligência artificial em jogo é sempre uma piada. A diferença é só se a piada tem graça."

## A cena

Você está andando de um canto a outro da arena com WASD. Sente que passou um tempo. Olha pra tela. Não há perigo. Ninguém te perseguindo, ninguém te julgando, nenhum cronômetro estourando. É um simulador de quadrado solitário.

Hora do antagonista.

Você quer um inimigo que se mova sozinho — sem input —, persiga o jogador de jeito reconhecível, seja ameaçador o bastante pra criar tensão, e mansão o bastante pra dar uma chance. Em três pinceladas: inteligência artificial. Em duas: lógica de pursuit. Em uma: vinte linhas de bash.

## O problema

Pra fazer um perseguidor decente, você tem que decidir três coisas:

1. **O algoritmo de movimento.** Como, dado que o inimigo está em `(ex, ey)` e o jogador em `(px, py)`, escolher pra onde ele vai no próximo tick?
2. **A velocidade relativa.** Se o inimigo for tão rápido quanto o jogador, ele *nunca* alcança (o jogador foge na reta). Se for muito mais lento, é inofensivo. Onde fica o ponto certo?
3. **Quando ele se move.** Todo tick? A cada dois? Em que momento do tick em relação ao movimento do jogador?

Em arena vazia (que é o que você tem agora), as três decisões podem ser triviais e funcionar. Quando o capítulo 9 introduzir ilhas, todas elas vão precisar revisão. O jeito mais honesto de aprender é começar simples e quebrar depois.

## Diagnóstico

### Heurística ou busca?

Existem duas filosofias pra fazer um inimigo perseguir.

A primeira é **heurística**: uma regra local, simples, sem memória. "Olha o jogador. Calcula a diferença. Anda na direção que reduz mais a diferença." Cada decisão é tomada em ~10 instruções, sem visitar grafo nenhum, sem alocar nada. É o que a Atari fazia em 1977 e é o que dá certo em 99% dos jogos modernos pra inimigos genéricos.

A segunda é **busca**: o inimigo simula caminhos possíveis até achar o melhor. BFS, A*, Dijkstra, IDA*. Isso é caro, e a única razão pra pagar o preço é quando a heurística *não funciona* — tipicamente, quando o mundo tem obstáculos que a regra local não enxerga.

A escolha racional é **começar com heurística**. Não porque ela é melhor — porque ela é *suficiente* até deixar de ser. Você se preocupa com o caso de falha quando ele aparecer. (Spoiler: vai aparecer no capítulo 9, quando as ilhas começarem a bloquear caminhos. No capítulo 10, BFS vai entrar em cena.)

### A heurística do eixo dominante

A regra que vamos usar tem nome técnico chato (*greedy axis-aligned pursuit*) e descrição de uma frase: **mova uma célula no eixo onde a distância até o jogador é maior**.

Em código:

```
dx = px - ex                  # quanto falta no eixo X
dy = py - ey                  # quanto falta no eixo Y

se |dx| >= |dy|:
    move horizontalmente em direção ao jogador
senão:
    move verticalmente em direção ao jogador
```

Em arena vazia, essa regra é equivalente a seguir uma reta diagonal-com-degraus do inimigo até o jogador. A trajetória parece zigue-zague suave. O número de ticks pra alcançar é `max(|dx|, |dy|)` — exatamente a *distância de Chebyshev*, a métrica que os enxadristas usam pra calcular movimento de rei.

Por que escolher o **maior** delta, e não o menor? Duas razões:

1. **Reduz a distância máxima primeiro.** Em jogos top-down, o jogador foge sempre na direção *menos coberta*. Se você atacar o eixo curto, o jogador escapa pelo longo. Atacar o eixo longo é o que aproxima a célula do alcance.
2. **Estabilidade visual.** O perseguidor faz "passos longos" no eixo dominante e "ajustes" no menor — parece mais natural que o oposto.

### O empate `|dx| == |dy|`

Quando os deltas são iguais, qual eixo você escolhe? Você tem três opções razoáveis:

- **Sempre o mesmo (X, por exemplo).** Determinístico, simples. Visual: o inimigo "anda em L".
- **Aleatório.** Mais natural. Custa um `RANDOM`.
- **Alternado.** Lembra do último eixo escolhido e troca. Visual: zigue-zague.

Pra começar, faça o que for menos código: deixa cair na escolha "X primeiro" naturalmente, com `if (( adx >= ady ))`. Os exercícios cobrem as alternativas.

### Speed ratio: por que igualdade é morte

Aqui está uma armadilha em que muito jogo cai. Se jogador e inimigo andam à mesma velocidade (1 célula por tick) e o inimigo persegue corretamente, o que acontece?

Em arena vazia, o jogador foge sempre na direção que aumenta a distância. Como o inimigo persegue, e ambos cobrem 1 célula/tick, *a distância nunca diminui*. Você acabou de implementar perseguição perfeita e ela nunca alcança ninguém.

Três saídas:

1. **Cooldown no inimigo.** Ele só se move a cada N ticks. Velocidade efetiva = 1/N células por tick.
2. **Movimento diagonal pro inimigo.** Cobre `max(|dx|, |dy|)` em vez de `|dx| + |dy|` por passo. Distância de Chebyshev em vez de Manhattan. Faz o inimigo *ganhar* mesmo a velocidades iguais (em arena vazia, o jogador 4-direcional perde 1 célula/tick em diagonal pro inimigo 8-direcional).
3. **Tick rate menor pro inimigo.** Tem o mesmo efeito do cooldown, mas separado.

O caminho mais limpo é o cooldown. Uma variável (`ENEMY_COOLDOWN=2`), uma checagem no loop (`if (( tick_count % ENEMY_COOLDOWN == 0 ))`). Pronto. Velocidade efetiva: 50% do jogador. Perseguidor real, mas evitável.

A escolha de N é o **dial principal de dificuldade do jogo**. N=1 é injogável (te alcança em segundos). N=4 é mole. N=2 é zona doce. Quando você for parametrizar dificuldade no fim do livro, esse número vai ser um dos primeiros a virar configurável.

## A solução

A função do inimigo, com tudo discutido acima:

```bash
move_enemy() {
    local dx=$((px - ex))
    local dy=$((py - ey))
    local adx=${dx#-}              # valor absoluto via remoção de '-'
    local ady=${dy#-}
    local sx=0 sy=0
    (( dx > 0 )) && sx=1
    (( dx < 0 )) && sx=-1
    (( dy > 0 )) && sy=1
    (( dy < 0 )) && sy=-1
    local nx=$ex ny=$ey
    if (( adx >= ady )); then
        nx=$((ex + sx))            # eixo X domina
    else
        ny=$((ey + sy))            # eixo Y domina
    fi
    if (( nx >= 0 && nx < W && ny >= 0 && ny < H )); then
        put_cell "$ex" "$ey" ' '
        ex=$nx; ey=$ny
        put_cell "$ex" "$ey" 'o'
    fi
}
```

Vale destacar três detalhes:

- **`${dx#-}` é valor absoluto baratíssimo.** Em bash, `${VAR#PADRÃO}` remove o prefixo `PADRÃO` se ele bater com o início da string. Se `dx=-7`, então `${dx#-}` é `7`. Se `dx=7`, fica `7`. Não precisa de `if` nem chamada de função externa. É um truquezinho que vale ter no bolso.
- **`sx`, `sy` são `sign(dx)`, `sign(dy)`.** Implementação meio crua porque bash não tem ternário direto. Quatro linhas pra um cálculo de duas, mas ficam claras. (Você poderia escrever `sx=$(( (dx > 0) - (dx < 0) ))` numa linha — mais elegante, menos legível pra quem nunca viu o truque. Escolha sua dor.)
- **Validação de borda mesmo pro inimigo.** Em teoria, em arena vazia, o inimigo nunca quer ir pra fora — ele está perseguindo o jogador, que está dentro. Mas `move_enemy` é uma função, e em programação você protege a função, não confia no chamador. Se um dia outro caminho de código mover o inimigo, a validação está lá.

E o loop, agora com cooldown:

```bash
ENEMY_COOLDOWN=2
tick_count=0

while true; do
    read_input
    move_player
    if (( tick_count % ENEMY_COOLDOWN == 0 )); then
        move_enemy
    fi
    tick_count=$((tick_count + 1))
    sleep "$TICK"
done
```

Note que o jogador move *toda iteração* e o inimigo move *uma a cada duas*. A ordem `read_input → move_player → move_enemy` é importante: o jogador anda primeiro, e o inimigo já vê a posição nova quando decide pra onde ir. Se invertesse, o inimigo decidiria com base na posição "anterior" do jogador — o jogador escaparia tickenda *antes* da reação do inimigo, ganhando 1 célula de vantagem efetiva por movimento. Inverter pode ser uma decisão de design (deixa o jogo mais fácil), mas é exatamente o tipo de coisa que parece bug e ninguém sabe explicar.

Rode. Coloque a posição inicial do inimigo num canto distante (`ex=35; ey=10`). Anda pra qualquer lado. Ele te segue. Ele *te alcança*. Tela final: `o#`. Você sente o cocô na garganta de um jogo que funciona.

## A lição

A grande lição aqui é mais filosófica:

> **Heurística é gratuita até deixar de ser.**

Toda computação séria está cheia de heurísticas que parecem soluções "simples demais" e funcionam por anos:

- Cache LRU é uma heurística — "o último a ser usado vai ser usado de novo". Não é teorema.
- Garbage collection geracional é uma heurística — "objetos jovens morrem cedo". Não é regra.
- Schedulers de SO usam heurísticas — "processo I/O-bound merece prioridade". Não é axioma.
- TCP usa contagem de hops como aproximação de latência. Não é medida real.

Cada uma dessas funciona até *o caso de uso* mudar. Cache LRU quebra quando você varre dataset gigante. GC geracional quebra com longo-vivo populoso. Scheduler quebra com workload novo. TCP quebra em rede satellite.

A reação correta a uma heurística que está funcionando é: deixa funcionando, e *saiba qual é o caso de quebra*. Quando ele aparecer, você troca por algo mais caro (e mais correto). A reação errada é trocar antes do caso aparecer — você paga preço e não ganha nada.

Pro nosso jogo, a heurística do eixo dominante vai quebrar quando obstáculos entrarem em cena. Vamos *ver* ela quebrar no capítulo 9. E só depois, no capítulo 10, vamos trocar por BFS. Resistir à tentação de "fazer direito desde o começo" é um exercício útil.

## Exercícios

1. **Tie-breaking aleatório.** Quando `adx == ady`, escolha o eixo aleatoriamente em vez de sempre X. Use `$RANDOM`. O jogo fica mais fácil, mais difícil, ou nenhum dos dois? Explique.

2. **Cooldown adaptativo.** Faça o cooldown começar em 4 e diminuir para 2 ao longo dos primeiros 20 segundos da partida. Você está vendendo "pressão crescente". Implementa, joga, e diz: a sensação ficou melhor que cooldown fixo, ou você prefere o ritmo constante?

3. **Heurística com preview.** Atualmente, se a célula que o inimigo escolheu for uma parede, o movimento é descartado e ele fica parado por 2 ticks. (Sem ilhas isso não acontece, mas vai acontecer.) Modifique pra: se o eixo dominante bloquear, *tente o secundário*. Se ambos bloquearem, fica parado. Esboce só o `if`/`else` extra. Esse é, basicamente, um sneak preview do problema do capítulo 9.

---

> Snapshot relevante: `git checkout cap-06` consolida os capítulos 1-6. Esse capítulo cobre o inimigo perseguindo via heurística do eixo dominante, com cooldown configurável. Em arena vazia, ele te alcança.
