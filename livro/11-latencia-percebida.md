# Capítulo 11 — Latência percebida vs real

> "Tecnicamente correto é a primeira metade. A outra metade é o que o jogador sente quando aperta a tecla."

## A cena

O jogo do capítulo 10 *funciona*. BFS persegue. Ilhas bloqueiam. Cooldown está ajustado. Você roda, joga uma partida tensa, perde no segundo 47 porque foi encurralado num corredor estreito. Ganha a próxima por reflexo puro. Em métricas, está perfeito: latência média de input ~15 ms, FPS efetivo ~30, pathfinding ótimo.

E ainda assim, jogando uma sequência de partidas, fica um sentimento difícil de articular. Algo é "duro". O `o` te alcançou e o jogo simplesmente acabou — o `X` apareceu por 400 ms, mensagem, fim. A colisão merecia mais. Quando você acerta uma curva apertada e desliza por dois espaços de uma ilha sem ser pego, deveria sentir alívio visual. Não sente. Quando o cronômetro chega aos últimos 5 segundos, deveria ter pressão. Não tem.

Esse capítulo é sobre o que separa um jogo *correto* de um jogo *gostoso*. Em jargão de game dev, a coisa tem nome: *game feel*, *juiciness*. É a diferença entre um carro que dirige e um carro que *sente* dirigir. Em código, é meia dúzia de detalhes que custam 30 linhas. Em produção, é a diferença entre o jogador querer mais uma partida ou fechar o terminal.

## O problema

A questão central é simples, mas escorregadia:

> **Por que dois jogos com a mesma latência objetiva podem ser percebidos como tendo latências diferentes?**

E corolário:

> **Como você usa essa diferença a seu favor sem mentir pro jogador?**

Vamos começar entendendo como a percepção humana realmente funciona.

## Diagnóstico

### O reflexo humano em três escalas

Existem três janelas de tempo que importam pra um jogo de ação:

| Janela        | Faixa típica  | O que acontece                                     |
|---------------|---------------|----------------------------------------------------|
| Detecção visual | 10–20 ms     | Limiar pra perceber que *algo* mudou na tela       |
| Reação simples | 200–250 ms    | Apertar tecla em resposta a um estímulo conhecido  |
| Reação cognitiva | 400–700 ms  | Perceber, entender, escolher, agir                 |

A latência de input do seu jogo (~15 ms) está abaixo do limiar de detecção. Isso é ótimo — significa que o jogador sente o jogo como *imediato*. Se a latência subisse pra 40 ms, ainda seria menor que reflexo, mas atravessaria a janela de detecção e o cérebro registraria "tem um delay". É exatamente esse cruzamento que provocou o "WASD está lento" do capítulo 7.

A reação simples (200 ms) é importante pra balancear cooldowns: se o seu inimigo se move uma vez por segundo, o jogador tem 5× a janela de reação pra responder; jogo trivial. Se move a cada 100 ms, é metade do reflexo; impossível. Os 120 ms efetivos do nosso `o` ficam logo abaixo do limiar de reação — você consegue, mas precisa antecipar. Tensão por design.

A reação cognitiva é onde "estratégia" mora. É o tempo de decidir contornar uma ilha por cima ou por baixo, ler a posição do inimigo, escolher rota. Pra esse jogo durar 60 segundos com 60 dessas decisões, você está pedindo do jogador foco quase ininterrupto. Pesado. Bom.

### A lei de Weber: por que diferenças pequenas em números pequenos importam mais

Tem um achado psicofísico do século XIX que é direto demais pra ignorar: a **lei de Weber-Fechner**. Em versão simplificada:

> O *quanto você nota* uma mudança é proporcional ao tamanho da grandeza original. Detectar mudança de 1 grama numa balança de 10 g é fácil; detectar 1 grama em 10 kg é impossível.

Aplicado a latência: a diferença de 15 ms entre 30 ms e 45 ms é gritante (50% maior, num regime onde o cérebro está medindo). A mesma diferença de 15 ms entre 200 ms e 215 ms é invisível. *Os mesmos 15 ms*, percebidos diferente porque o referencial mudou.

Isso explica três coisas:

1. **Por que 50 ms parece lento e 30 ms parece responsivo** (cap. 7). A diferença é grande na faixa em que o cérebro está medindo.
2. **Por que otimizar de 200 ms pra 180 ms quase nunca é notado.** Você gastou esforço numa região onde o cérebro não está calibrado.
3. **Por que jogos online com latências altas (>100 ms) se sentem "iguais" mesmo variando bastante**, mas jogos locais com latências baixas (<50 ms) parecem ter qualidades muito diferentes.

A consequência prática: **se você estiver na faixa baixa, cada milissegundo importa muito mais do que parece. Se estiver na faixa alta, esqueça.**

### Game feel: como criar a sensação de peso e impacto

*Game feel* é a soma de dezenas de detalhes que dão substância ao que está acontecendo na tela. Em jogos AAA, isso vira uma disciplina — *Steve Swink* escreveu um livro inteiro chamado *Game Feel* em 2008. Os ingredientes principais:

- **Feedback imediato.** Toda ação relevante do jogador produz uma reação visível, dentro do limiar de detecção.
- **Anticipação e follow-through.** Eventos importantes têm um *antes* (o jogador é avisado que algo vai acontecer) e um *depois* (o evento gera consequência visual além do estritamente necessário).
- **Exageração.** Reações exageradas frequentemente *parecem* mais corretas que reações precisas. Um inimigo que recua dois espaços ao ser tocado parece mais "vivo" do que um que recua um.
- **Variabilidade contextual.** A mesma ação em contextos diferentes produz feedbacks ligeiramente diferentes. Quebra a sensação de robô.

Pro nosso jogo de bash terminal, você não tem screen shake, partículas, controller rumble, ou áudio. Você tem três alavancas:

- **Caractere** (mudar o que aparece na célula).
- **Cor** (sequências ANSI de cor).
- **Tempo** (pequenos sleeps no instante certo).

Combinando essas três você produz mais feel do que parece.

### Aplicações concretas no jogo

**1. Animação de derrota.** Hoje, ao perder, o `X` aparece por 400 ms, mensagem, fim. Pode ser melhor: o `X` *pisca* três vezes (alternar `X` e ` `, 100 ms cada), e *então* a mensagem aparece. Tempo total similar (300-400 ms), feel completamente diferente. O cérebro registra "evento aconteceu" muito mais do que registraria um `X` estático.

```bash
end_lose() {
    for ((i=0; i<3; i++)); do
        put_cell $px $py 'X'
        sleep 0.08
        put_cell $px $py ' '
        sleep 0.08
    done
    put_cell $px $py 'X'
    result="Voce foi pego em $(( SECONDS - start_secs ))s."
    sleep 0.3
    exit 0
}
```

**2. Cor ao se aproximar do limite.** Nos últimos 10 segundos, a cor do tempo vira amarelo. Nos últimos 5, vermelho. Tempo restante "alarma". Custo: três sequências ANSI, uma comparação. Uma linha por estado.

```bash
render_hud() {
    local remaining=$(( DURATION - (SECONDS - start_secs) ))
    local color='\033[0m'                          # padrão
    (( remaining <= 10 )) && color='\033[33m'      # amarelo
    (( remaining <= 5 )) && color='\033[31m'       # vermelho
    printf '\033[%d;1H%bTempo: %2ds\033[0m  |  WASD: mover  |  Q: sair' \
        $((H+2)) "$color" "$remaining"
}
```

**3. Frame de feedback no movimento do inimigo.** Quando o `o` está adjacente ao jogador (Manhattan distance == 1), mostre `O` (maiúscula) em vez de `o`. Sutil, mas o cérebro pega a mudança. Pressão visual aumenta no momento certo.

```bash
move_enemy() {
    bfs_next_step $ex $ey $px $py
    (( bfs_dx == 0 && bfs_dy == 0 )) && return
    put_cell $ex $ey ' '
    ex=$((ex + bfs_dx)); ey=$((ey + bfs_dy))
    local dist=$(( ${dx#-} + ${dy#-} ))
    local glyph='o'
    local d_x=$((ex - px)); d_y=$((ey - py))
    local adx=${d_x#-} ady=${d_y#-}
    (( adx + ady <= 2 )) && glyph='O'              # adjacente: caixa alta
    put_cell $ex $ey "$glyph"
}
```

**4. Pré-anuncio sonoro do término.** Bash não tem áudio, mas tem `\a` — o BEL. Maioria dos terminais traduz isso pra um beep curto (ou pisca, dependendo da config). Acionar `printf '\a'` quando faltam 5 e quando faltam 0 segundos: aviso e estouro. *Tomara que o beep esteja ligado.*

### O custo de feel: tempo de produção, não tempo de execução

Cada um desses detalhes custa pouquíssimo CPU. O custo é *de produção* — você precisa pensar em cada momento onde o jogo pode "respirar mais". Isso é design, não engenharia. A engenharia entra na hora de implementar, e raramente é a parte difícil.

A regra empírica que muita gente em game dev usa:

> **Pra cada hora de gameplay, espere gastar três horas em feel.**

Pro nosso jogo de 60 segundos, isso parece exagero — ele tem 5 minutos de gameplay no total, e você não vai gastar 15 horas em feel. Mas a *proporção* é a parte importante: feel sempre toma muito mais tempo do que parece, porque cada detalhe é pequeno e os pequenos somam. E o *retorno* sobre tempo investido em feel é, perto do final do projeto, frequentemente *maior* que o retorno sobre tempo investido em features novas.

## A solução

Não há "uma" solução nesse capítulo — há um *conjunto* de pequenas melhorias. Aplique todas ou só as que parecerem essenciais:

- Animação de derrota com piscar do `X`.
- Cor escalada do contador de tempo.
- `O` maiúscula quando inimigo está adjacente.
- Beep nos avisos de 5 e 0 segundos.

Joga depois. Compara com a versão sem nada disso. A diferença em métrica é zero. A diferença em sensação é o jogo passando de "demonstração técnica" pra "demo jogável".

## A lição

Três lições, em ordem de urgência:

> **Tecnicamente correto é metade. Sensação é a outra metade. Você não terminou o sistema enquanto não cuidou das duas.**

Aplica a jogos, mas também:

- A latência *medida* duma API REST é menor que a latência *percebida*, que inclui spinner aparecer, layout reflow, animação de transição. Otimizar só a primeira deixa dinheiro na mesa.
- A confiabilidade *medida* dum sistema é menor que a confiabilidade *percebida*, que inclui mensagens claras quando algo dá errado. 99.99% sem mensagens de erro úteis parece pior que 99.5% com mensagens excelentes.
- A "qualidade" dum CLI é, em parte, sobre cores, alinhamento, mensagens humanas, fallbacks bonitos.

> **Use a Lei de Weber a seu favor: invista em otimização *onde o cérebro vai notar* e ignore o resto.**

Em latência: 30→15 ms importa, 200→185 ms não. Em loading: 1s→0.5s importa, 30s→29s não. Em qualidade de imagem: 480p→720p importa, 1080p→1440p quase não. Você tem orçamento finito; gaste em diferenças que o usuário sente.

> **Feel é tempo de design, não tempo de código.**

Cada detalhe de feel custa minutos de implementação e meses de notar a oportunidade. Não dá pra acelerar a parte de notar; dá pra criar o hábito de procurar. Cada vez que o jogo "termina sem cerimônia", "começa sem ruído", "muda de estado em silêncio", você deixou um detalhe na mesa. Quando você se acostumar a ver esses momentos, vai querer encher cada um.

## Exercícios

1. **Anti-frustration.** Quando o jogador é pego nos primeiros 5 segundos da partida (sem chance real de fugir), exiba uma mensagem específica em vez da padrão — algo tipo "Comecou apertado!". Onde no código você decide isso? Que outros casos especiais valem mensagens próprias?

2. **Trail do inimigo.** Em vez de apagar a posição anterior do `o` com espaço, deixe um `.` (rastro) por 2 ticks antes de virar espaço. O jogador "vê o caminho" do inimigo. Implementa. Mede: ele te ajuda a fugir, te confunde, ou nenhum dos dois?

3. **Pulso de tempo.** A cada segundo cheio, dispare um `printf '\a'` (beep). O jogador *ouve* o tempo. É legal por 5 segundos e enlouquecedor por 60? Ou o oposto? Joga e descreve.

---

> Snapshot relevante: `git checkout cap-11-game-feel` — fork do `cap-10` com as melhorias de feel deste capítulo aplicadas: animação de derrota, cor do tempo, glyph do inimigo adjacente, beeps de aviso. Mecanicamente igual ao capítulo 10; visceralmente diferente. (O `main` do repositório segue por outro caminho — o cap. 12, que mantém o jogo "limpo" de feel pra deixar a comparação clara.)
