# Capítulo 12 — Decisões de design como conteúdo

> "A diferença entre fácil e difícil cabe num número. Achar qual número é o trabalho."

## A cena

Você terminou o capítulo 11 e o jogo está completo: BFS, geração procedural, feel polido. Manda pra um amigo testar. Ele joga três partidas. Ganha todas. Manda mensagem:

> "tá fácil"

A primeira reação é defensiva. *Como assim fácil?* Mas você joga você mesmo, sabendo o que tá olhando. Vê o quadrado correr em linha reta até bater na borda. Vê uma ilha — passa por cima dela. Outra — passa por baixo. Não há *escolha*. As ilhas estão lá, mas não interferem. O `o` te alcança às vezes só porque você foi descuidado, nunca porque te encurralou.

A próxima reação é mexer no código. Adicionar um segundo inimigo. Aumentar `ENEMY_COOLDOWN`. Reduzir `DURATION` pra 30 segundos. Antes de qualquer linha, você para. *Onde, exatamente, está a falha?* O jogo *funciona*; é a *experiência* que não atinge.

A resposta vai ser uma constante em arquivo de configuração. Mais especificamente: o **tamanho** das ilhas. Pequenas demais. Trocando o número, o jogo muda inteiro. E a história desse capítulo é entender por quê.

## O problema

Quando o jogador relata "tá fácil", a tentação é responder com **mais coisa**: mais inimigos, mais regras, mais features. Quase sempre é a resposta errada — adicionar conteúdo é caro e não garante que a sensação muda.

A pergunta certa é mais sutil:

> **Qual decisão de balanceamento já existente no jogo está produzindo a experiência insuficiente?**

Toda variável de configuração — tick, cooldown, duração, tamanho de ilha, quantidade de ilhas, velocidade relativa, dimensão da arena — é um *dial* de game design. Mexer um sentido errado é elegantemente desastroso; mexer no certo é gratuito. Saber qual dial mexer é tudo.

## Diagnóstico

### O conceito que faltava: penalidade por escolha errada

No estado do capítulo 9, ilhas têm formas 1×1, 2×1, 1×2, 2×2. O maior caso é uma ilha de 2 células de comprimento. Imagine que você está fugindo do `o` e tem uma ilha 2×2 entre vocês. Há dois caminhos: por cima ou por baixo. Quanto vai te custar escolher o "lado errado"?

Quase nada. A diferença entre o caminho mais curto e o segundo mais curto é ~1 ou 2 células. Em movimento de 30 ms por célula, a penalidade são ~50 ms. *Imperceptível.* Em prática, qualquer lado serve. O jogo não pede decisão; pede execução.

Agora dobre o tamanho: ilhas 4×2, 2×4, 6×4, 4×6, 6×6, 8×4, 4×8. Considere uma ilha 8×4 entre você e a saída. O caminho pelo lado curto (4) custa muito menos que o lado longo (8). Diferença: 4 células. Em movimento, ~120 ms. **Um ciclo inteiro de movimento do inimigo.**

A penalidade por escolha errada acabou de virar **percebível** e **consequente**. Você decide um lado, e se decidir errado, o `o` ganha tempo.

> **Sem penalidade real por escolha errada, não existe dilema. Sem dilema, não existe decisão. Sem decisão, não existe gameplay.**

A inflexão entre "ilhas decorativas" e "ilhas táticas" não está num algoritmo — está numa constante.

### O que a constante mexe (e o que ela não mexe)

Trocar o tamanho das ilhas pareceu uma única mudança. Não é. Vamos enumerar o que muda *além* do tamanho aparente:

- **Penalidade por lado errado** (acima de tudo).
- **Densidade visual da arena.** Mais células ocupadas, sensação de "lugar com geografia".
- **Distância média entre ilhas.** Caminhos viram corredores.
- **Cantos cegos.** Ilhas grandes criam zonas onde o jogador ou o inimigo desaparecem da vista um do outro.
- **Frequência de retentativas no `gen_arena`.** Ilhas grandes em arena pequena cabem em menos lugares — você reduziu o número de mapas válidos disponíveis. Talvez precise reduzir `N_ISLANDS_MAX` pra compensar.

A última merece destaque: você não muda *uma* coisa quando muda uma constante. Há acoplamento. O ajuste de tamanho exigiu ajustar quantidade (de 4-6 pra 3-4) — porque o número de mapas válidos com 6 ilhas grandes em arena 40×20 é quase zero. Você só descobriu isso jogando. A teoria não te avisou.

### Outros dials e o que cada um faz

Pro nosso jogo, as constantes que importam pra design (não pra performance) são:

| Constante              | O que controla              | Resposta a +50%     |
|------------------------|-----------------------------|---------------------|
| `TICK`                 | Cadência geral              | Tudo desacelera     |
| `ENEMY_COOLDOWN`       | Velocidade do inimigo       | Jogo mais fácil     |
| `DURATION`             | Tempo de partida            | Mais resistência exigida |
| `N_ISLANDS_*`          | Densidade do mapa           | Mais corredores e becos |
| `tamanho de ilha`      | Penalidade por decisão      | **Inflexão tática** |
| `posição inicial`      | Distância inicial           | Mais ou menos warm-up |
| `W`, `H`               | Tamanho da arena            | Mais espaço pra fugir |

Cada uma dessas tem efeito *não-linear*. Aumentar `DURATION` em 50% não deixa o jogo 50% mais difícil — em algum ponto, a dificuldade pula porque a probabilidade do inimigo te alcançar pelo menos uma vez tende a 1. Idem `ENEMY_COOLDOWN`: tirar 50% pode passar de "tenso" pra "injogável".

A intuição empírica é que **alguns dials produzem mudanças de quantidade, outros produzem mudanças de qualidade**. `DURATION` é quantidade — joga mais, mesma experiência. Tamanho de ilha é qualidade — muda a *natureza* da decisão a cada movimento.

A experiência de design é, em parte, saber distinguir os dois.

### Quando "bug" é game design

Aqui mora um insight que viola o instinto de programador. No estado pós-capítulo 9, ilhas pequenas, o jogador não estava sentindo desafio. Você poderia ter chamado isso de "bug" — "o jogo está fácil demais". E poderia ter "consertado" com mais código: introduzir velocidade variável, segundo inimigo, comportamento adaptativo. Funções novas, mais lógica, mais bugs novos.

Você fez algo diferente: trocou um número. O bug não estava na lógica; estava no balanceamento. A diferença entre "feature ausente" e "constante mal escolhida" é ortogonal a tamanho de código mas paralela a impacto. Cada vez que você sentir que "o sistema precisa de mais", pergunte primeiro se o sistema *precisa de mais ajuste*.

Vale formalizar isso:

> **Antes de adicionar feature, esgote o ajuste de balanceamento. Sempre. Em jogos, em UX, em sistemas operacionais, em distribuídos.**

Você nunca vai saber se a feature é necessária se nunca tiver experimentado o sistema bem balanceado.

## A solução

A mudança que destravou tudo:

```bash
# Antes
case $shape in
    0) sw=1; sh=1;;
    1) sw=2; sh=1;;
    2) sw=1; sh=2;;
    3) sw=2; sh=2;;
esac

# Depois
case $shape in
    0) sw=6; sh=4;;
    1) sw=4; sh=6;;
    2) sw=6; sh=6;;
    3) sw=8; sh=4;;
    4) sw=4; sh=8;;
esac
```

E o ajuste de quantidade que veio reboque:

```bash
N_ISLANDS_MIN=3
N_ISLANDS_MAX=4
```

Cinco linhas de diff. O jogo mudou de gênero.

Joga depois. Você se aproxima de uma ilha 8×4 e ela bloqueia *visualmente* sua ideia inicial — você precisa decidir se contorna por baixo (curto) ou por cima (longo). Se errar, o `o` ganha terreno. Você corrige a rota no meio, perde tempo. Sente o erro.

Você acabou de transformar uma feature *já presente* (ilhas) em mecânica *de fato*. O código que faz a coisa é exatamente o mesmo. Só os números são diferentes.

## A lição

Três lições:

> **Antes de adicionar feature, esgote o ajuste de balanceamento.**

Quando o usuário diz "está faltando algo", a pergunta não é "que feature adicionar?". É "qual constante atual está produzindo a sensação errada?". A resposta segunda costuma ser cinco minutos de trabalho; a primeira, cinco semanas.

Esse princípio aparece em outros lugares:

- **UX:** quando "o app está confuso", a resposta é frequentemente *menos opções com defaults melhores*, não mais customização.
- **APIs:** quando "está lento", às vezes é *cache TTL ajustado*, não nova arquitetura.
- **Distribuídos:** quando "está flaky", às vezes é *timeout ajustado*, não retry exponencial complexo.
- **Onboarding:** quando "ninguém termina", às vezes é *menos passos*, não tutorial novo.

> **Algumas constantes produzem mudanças de quantidade; outras, mudanças de qualidade. Saber distinguir é a diferença entre balancear e reinventar.**

Mexer no `DURATION` muda *quanto* o jogo dura. Mexer no tamanho de ilha muda *que tipo de jogo* o jogo é. Você não vai descobrir qual é qual lendo código — só jogando e medindo a sensação. Investe nesse hábito.

> **Bug e game design são vizinhos. Trate o sintoma, não a causa, até descobrir qual é qual.**

Quando o jogador diz "tá fácil", o sistema *provavelmente está funcionando como projetado*. O projeto é que está errado. O código não tem culpa. Você não precisa "consertar" código; precisa *re-decidir* design. A bash agradece.

A versão prática: **manter um arquivo de constantes (ou seção dedicada do script) onde tudo o que afeta sensação está reunido.** Pra esse jogo, são uns dez números. Tê-los juntos transforma "ajustar feel" de "caçar valor magic em 200 linhas" pra "experimentar valores numa lista". Pequena mudança de organização, grande mudança de iteração.

```bash
# === Game balance ===
W=40
H=20
TICK=0.03
ENEMY_COOLDOWN=4
DURATION=60
N_ISLANDS_MIN=3
N_ISLANDS_MAX=4
# Ilha shapes: editar dentro de place_islands()
```

Quando outro alguém te pedir pra "deixar mais difícil", você vai abrir esse bloco e mexer um número. Resultado em segundos.

## Exercícios

1. **Inverter o dial.** Volte as ilhas pra 1×1 e 2×2 e jogue 5 partidas. Anote, partida a partida, em qual segundo o `o` te alcançou (ou se você ganhou). Volte pra 6×4 e maior e repita. Diferença estatística pequena ou grande? Diferença subjetiva pequena ou grande? Quais batem?

2. **Tier de dificuldade.** Crie três presets — `EASY`, `NORMAL`, `HARD` — cada um ajustando 3 a 5 constantes simultaneamente. Pense em qual *combinação* faz cada nível, não em "o nível é só `ENEMY_COOLDOWN` mais agressivo". Quais constantes você muda em todos os tiers? Quais permanecem fixas?

3. **A diff de fácil pra difícil cabe num pull request?** Se sim, refatore sua linha de balanceamento pra um arquivo `balance.conf` separado, lido com `source`. Vantagens e desvantagens em relação a hardcoded? Em qual cenário cada solução vence?

---

> Snapshot relevante: `git checkout cap-12` — estado final do jogo, marco real do desenvolvimento. Cobertura: dobra das ilhas, ajuste reboque de quantidade, formalização de "balance constants" como conceito de design. Cinco linhas de diff que mudaram a natureza do jogo.
