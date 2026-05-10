# Capítulo 4 — Quem controla quem

> "Aperte a tecla; depois pergunte o que ela significa; depois decida se obedece. Nessa ordem."

## A cena

No fim do capítulo passado, o `#` apareceu na arena. Apareceu e ficou. Você apertou W com vontade, esperando subida triunfante, e o quadrado nem se moveu. Era esperado — `update_world` continua um *no-op*. Mas é hora de plugar.

Esse capítulo é onde o jogo começa a *responder*. Você vai mapear quatro teclas a quatro direções, fazer o quadrado andar célula por célula, e decidir o que acontece quando ele tenta atravessar a parede. Nada disso é difícil. Mas tem três decisões que parecem cosméticas e não são, e elas vão definir o feel do jogo daqui pra frente.

## O problema

A coisa parece simples — "se W, sobe; se A, anda pra esquerda" — e pega num detalhe atrás do outro:

1. **Como traduzir a tecla em movimento** sem misturar com o resto da lógica? Você não quer espalhar `case $k in w) py=...` pelo código.
2. **Quanto o jogador anda por tick?** Uma célula? Várias? Depende de quanto tempo a tecla ficou apertada?
3. **O que acontece quando ele tenta sair da arena?** Para na parede? Aparece do outro lado (wrap-around)? Ricocheteia?
4. **Se o jogador apertou três teclas no mesmo tick** (W, depois A, depois W de novo), o que vale?

Toda escolha aqui tem implicação. Vamos uma de cada vez.

## Diagnóstico

### Tecla, intenção, comando: três coisas diferentes

A maioria dos bugs sutis em controle vem de confundir três conceitos que parecem o mesmo:

- **Tecla** é o byte bruto que chegou no buffer. `w`, `\033`, `q`. Nesse nível, o jogo nem precisa saber que existe um jogador.
- **Intenção** é o que o jogador *queria expressar*. "Subir." "Sair." "Atirar." Na maioria dos jogos modernos, intenção é abstraída em "actions" — `MOVE_UP`, `QUIT` —, configuráveis pelo usuário (rebind de teclas).
- **Comando** é a operação concreta que vai rodar no estado do mundo. "Subtrair 1 de `py` se a célula acima estiver livre."

Você tem que atravessar essa cadeia toda em algum momento. Onde você corta cada estágio é decisão de design. Em projetos pequenos, dá pra cortar atalho — e tudo bem, desde que você saiba que cortou. Em projeto sério, separar te dá rebind, replay, multiplayer e testabilidade praticamente de graça.

Pro nosso jogo, vamos cortar atalho mas com cuidado: a tecla vira *direção* (uma intenção simples, codificada como `U`, `D`, `L`, `R`), e a direção vira *comando* dentro de `move_player`. Duas etapas, em vez de uma.

### Última tecla vence

Já tocamos nisso no capítulo 2, vale martelar. Quando você drena o buffer no início do tick, pode ler várias teclas. A política de qual delas conta é uma decisão de design.

Pra movimento contínuo, **a última tecla vence**: o jogador apertou W e A bem rápido — ele estava reconsiderando, e a vontade *atual* dele é A. Processar W também faria o jogador andar uma célula pra cima e *depois* uma pra esquerda, no mesmo tick — velocidade dobrada por mashing, e direção indo pra dois lugares.

```bash
read_input() {
    local k
    last_dir=""                   # reset: cada tick é uma intenção fresca
    while read -rsn1 -t 0.001 k; do
        case "$k" in
            w|W) last_dir=U ;;    # sobrescreve qualquer valor anterior
            s|S) last_dir=D ;;
            a|A) last_dir=L ;;
            d|D) last_dir=R ;;
            q|Q) exit 0     ;;
        esac
    done
}
```

O reset `last_dir=""` no começo é o que faz o jogador *parar* quando a tecla é solta. Sem ele, a última direção persiste tick após tick, e o quadrado vira um carro com acelerador travado. Pra ação rápida tipo a do nosso jogo, isso é horrível. Pra um snake-like, seria essencial. Saber *qual* dos dois você quer é mais importante que escolher um deles.

### Uma célula por tick

Quanto o jogador anda em cada tick? Você tem três opções e a decisão muda o gênero do jogo.

| Estilo                 | Exemplo de movimento  | Sensação      | Quando faz sentido          |
|------------------------|-----------------------|---------------|-----------------------------|
| 1 célula por tick      | Snake, Sokoban        | Discreto      | Grid puzzles, ação cadenciada |
| N células por tick     | Pong                  | Veloz         | Reflex games                  |
| Subcélula (smoothing)  | Plataformers modernos | Fluido        | Quando você tem GPU          |

Pro nosso jogo, **uma célula por tick**. Dois motivos:

1. **Cadência consistente.** Tick = movimento. Você sempre sabe onde o jogador *vai estar* no próximo frame, dado o input. Isso simplifica colisão (capítulo 6) e BFS do inimigo (capítulo 10).
2. **Velocidade controlável via tick rate.** Quer o jogador mais rápido? Diminui o tick. Não precisa código novo, só um número.

A consequência é que você precisa atenção ao *speed ratio* entre jogador e inimigo. Se ambos andam 1 célula por tick e o inimigo persegue diretamente, o jogo é um empate eterno (Manhattan distance constante). Pra dar tensão, o inimigo precisa andar *menos* que o jogador, ou andar diagonal, ou ser mais esperto. O capítulo 5 vai cuidar disso.

### Limites como invariante

Quando o jogador tenta sair da arena, três comportamentos plausíveis:

- **Parar na parede.** O movimento é simplesmente ignorado.
- **Wrap-around.** Sai da direita, entra pela esquerda.
- **Ricochetear.** Bate e volta.

Pro nosso jogo, parar é o certo — a arena é fechada por design, e wrap quebraria a tensão geográfica de "ele tá te encurralando no canto".

A maneira *errada* de implementar isso é: mover o jogador, depois checar se ficou fora, depois desfazer. Você está acoplando movimento com correção, e quando o "desfazer" envolver redesenhar, vai ter um frame de glitch. A maneira certa é o padrão **candidate state**:

```bash
move_player() {
    local nx=$px ny=$py            # candidato começa igual
    case "$last_dir" in
        U) ny=$((py-1)) ;;
        D) ny=$((py+1)) ;;
        L) nx=$((px-1)) ;;
        R) nx=$((px+1)) ;;
        *) return ;;               # sem direção, sem trabalho
    esac
    if (( nx >= 0 && nx < W && ny >= 0 && ny < H )); then
        put_cell "$px" "$py" ' '   # apaga o anterior
        px=$nx; py=$ny             # confirma a posição
        put_cell "$px" "$py" '#'   # desenha novo
    fi
}
```

Você calcula uma *posição candidata*, valida, e só então aplica. O estado real (`px`, `py`) só muda se a validação passar. Renderização também só roda no caminho válido — sem tela piscando posição inválida.

Esse padrão se generaliza: em estados mais complexos (várias variáveis, várias regras de validação), construa um estado candidato completo, valide tudo, e só então comite. É a versão estado-da-arte do "trust but verify" — só que sem o trust.

## A solução

Plugue `move_player` no loop, depois de `read_input`:

```bash
while true; do
    read_input
    move_player
    sleep "$TICK"
done
```

`update_world` virou só `move_player`. Vai crescer no capítulo 5 (inimigo), 6 (colisão), 7 (otimização). Por enquanto, é uma linha.

Rode. WASD agora move o quadrado, uma célula por tique-taque. Apertou contra a parede? Para. Apertou várias teclas no mesmo tick? Vence a última. Soltou tudo? Para. *Funciona*.

Pode parecer pouco código pra um capítulo. É. Mas se você pegar só esse trecho e colar num projeto novo, com `read_input` e `move_player` separados em funções pequenas, com a regra "última tecla vence" explicitada, com o padrão candidate state, *você acabou de copiar a estrutura de input de qualquer jogo 2D top-down*. Tudo o que vier vai encaixar nisso.

## A lição

A lição grande dessa parte é a separação **tecla → intenção → comando**.

```
[byte do buffer]    →  read_input    →  [direção: U/D/L/R/""]
[direção]           →  move_player   →  [novo estado: px, py]
```

Em produção, a primeira seta vira um sistema de "input action map" (configurável, com rebind, com gravação pra replay, com sincronização pra multiplayer). A segunda seta vira um sistema de "command pattern" (com undo, com dispatch pra rede, com testes unitários). Você não precisa de nada disso pra um jogo de 200 linhas em bash. Mas se uma hora precisar, a estrutura está pronta pra inflar — porque os pedaços já estão separados.

A versão genérica desse princípio é mais antiga que jogos:

> **Não confunda o evento com a intenção, nem a intenção com a operação.**

Aplicações onde isso aparece e dói quando ignorado:

- Forms web (`onChange` do input ≠ valor parseado ≠ submit).
- Editores de texto (tecla ≠ comando ≠ transação no buffer).
- CLIs (argv ≠ flags parseadas ≠ ação a executar).
- APIs REST (body recebido ≠ DTO validado ≠ chamada à camada de serviço).

Cada uma dessas é o mesmo padrão, com palavras diferentes. Quando você sentir o impulso de pegar o byte cru e jogar direto na lógica de domínio — pare. Crie a camada do meio.

## Exercícios

1. **Setas também.** As setas mandam três bytes: `\033`, `[`, e uma das letras `A` (cima), `B` (baixo), `C` (direita), `D` (esquerda). Modifique `read_input` pra reconhecê-las também. Dica: depois de ler `\033`, leia mais 2 bytes com timeout curto — se faltar tecla, é só Esc, e você pode tratar como "sair" ou ignorar. Discuta a ambiguidade.

2. **Modifier de velocidade.** Suporte Shift+W como "andar duas células pra cima num tick". Em terminal, *você não recebe Shift como tecla* — letras maiúsculas (`W` em vez de `w`) são o que você tem. Como mapear `W` pra "duas pra cima" e `w` pra "uma pra cima"? Onde isso quebra a invariante "uma célula por tick", e como você refrasearia a invariante depois da mudança?

3. **Wrap toroidal.** Em vez de parar na parede, faça o jogador sair por um lado e entrar pelo outro. (`x = (x + W) % W`, mesmo idea pra `y`.) Jogue assim por uns minutos e diga: o feel mudou pra qual gênero? E o que isso vai fazer com a IA do inimigo, que ainda nem existe?

---

> Snapshot relevante: `git checkout cap-06` consolida os capítulos 1-6. Esse capítulo cobre input mapeado a direção e movimento candidate-state com colisão de borda. O quadrado finalmente anda.
