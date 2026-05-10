# Capítulo 3 — O primeiro frame

> "Antes de mexer, mostra. Antes de mostrar, posiciona. Antes de posicionar, mede."

## A cena

Seu programa do capítulo 2 está vivo, mas é um zumbi: respira a 20 Hz, escuta WASD, sai com `q`, e não mostra absolutamente nada. Você roda e fica olhando pra uma tela preta perguntando se o tick tá rodando mesmo. (Tá. É só ele não ter o que dizer.)

Hora de empurrar o primeiro pixel. Ou melhor: o primeiro caractere. Você quer ver duas coisas na tela:

- Uma **moldura retangular** que delimita a arena. Desenhada uma vez, fica.
- Um **quadrado** dentro dela, que vai eventualmente se mexer (não nesse capítulo — aqui ele só *aparece*).

E você quer fazer isso sem redesenhar a tela inteira 20 vezes por segundo, porque qualquer um que já viu um terminal piscar a 20 Hz sabe que é horrível.

## O problema

A primeira tentação é simples e errada: a cada tick, limpa a tela e redesenha tudo do zero. Funciona pra prototipar uma vez, falha quando você liga o jogo de verdade.

Os sintomas:

- **Flicker.** Há um instante entre "tela limpa" e "tudo desenhado de novo" em que a tela aparece em branco. Em 20 Hz, esse instante vira faísca visível, especialmente em terminais com VSync desligado ou rede lenta (SSH).
- **Banda larga gasta à toa.** Você está mandando ~1000 caracteres por tick (40×20 + bordas), 20 vezes por segundo = 20 KB/s de output só pra desenhar o que não mudou.
- **CPU gasto à toa.** O terminal precisa parsear cada um desses caracteres, mover cursor, etc. Em terminal local, irrelevante. Em terminal remoto via SSH em link ruim, perceptível.

A solução: **render incremental**. Desenha o que muda, deixa o resto quieto. Nesse capítulo você vai precisar saber duas coisas pra fazer isso:

1. Como **posicionar o cursor** numa célula arbitrária da tela.
2. Como **mapear coordenadas da arena** (`x, y` da sua lógica) pra **coordenadas do terminal** (linha, coluna do que o `stty` enxerga).

## Diagnóstico

### O sistema de coordenadas do terminal

O terminal pensa em **linhas e colunas**, não em **x e y**. A linha 1 é o topo, a coluna 1 é a esquerda, e ambas são *1-indexed* — herança das máquinas de escrever, e por isso conta de 1, não de 0. Algumas ferramentas (como `tput`, que você vai conhecer abaixo) escolheram ser *0-indexed* só pra confundir. As sequências ANSI cruas são 1-indexed; o `tput cup` é 0-indexed. Anote no caderno.

A origem (0,0 ou 1,1, dependendo da ferramenta) é o **canto superior esquerdo**. O eixo *vertical cresce pra baixo*. Se você está acostumado com plano cartesiano da matemática, prepare o cérebro: `y=0` é o topo, `y=H-1` é o fundo.

### Posicionando o cursor

Existem dois caminhos pra mover o cursor:

```bash
tput cup 5 10           # 0-indexed: linha 5, coluna 10
printf '\033[6;11H'     # 1-indexed: linha 6, coluna 11 (mesma posição)
```

Os dois fazem a mesma coisa. O `tput` é uma ferramenta do `ncurses` que olha o terminfo do seu terminal e decide a sequência ANSI correta — em terminais antigos exóticos, ela pode ser diferente. Pra terminais modernos (xterm, gnome-terminal, kitty, alacritty, etc.), o ANSI cru funciona e é o padrão de fato. Por enquanto, vou usar `tput` porque é mais legível. Você vai ver no capítulo 7 que essa decisão tem um preço.

### O mapeamento arena ↔ terminal

Vai dar pra distinguir três sistemas de coordenadas no projeto:

- **Arena (lógica do jogo):** `x` de 0 a W-1, `y` de 0 a H-1. Origem no canto superior esquerdo da arena. *0-indexed.*
- **Terminal:** linha e coluna que o cursor enxerga. *Depende da ferramenta* (1-indexed em ANSI, 0-indexed em tput).
- **Tela inteira:** o que o usuário vê — inclui bordas, HUD, mensagens.

A regra é manter a *lógica* em coordenadas da arena, e converter pra terminal só na hora de desenhar. Se a borda da arena ocupa a linha 0 do terminal (`tput`), então `arena_y=0` vira `terminal_row=1`. Em código:

```bash
put_cell() {
    # Recebe (x, y) da arena (0-indexed, sem bordas) e um caractere
    tput cup $(($2 + 1)) $(($1 + 1))
    printf '%s' "$3"
}
```

A função `put_cell` é o único ponto de tradução. Todo o resto do jogo trabalha em coordenadas da arena, sem se preocupar com bordas, ofsets, HUD ou qualquer outro detalhe da tela. Esse é o tipo de abstração que parece exagerada em projetos pequenos e te salva quando o projeto cresce.

### Render incremental, primeira versão

A ideia é simples: a tela tem três camadas de atualização.

1. **Cenário fixo (bordas).** Desenhado uma vez, na inicialização. Nunca redesenhado.
2. **Entidades móveis (jogador).** A cada movimento, *apaga* a célula antiga e *desenha* na nova.
3. **HUD.** Desenhado a cada tick (atualiza o tempo restante).

Como uma célula apagada vira espaço em branco e o cenário fixo nunca sobrepõe entidades móveis, a coisa funciona. Se um dia você adicionar terreno que entidades possam atravessar (ilhas, no nosso caso futuro), vai ter que repintar o tile correto sob o jogador, não só um espaço. No capítulo 9 isso vira tópico. Por enquanto, espaço em branco basta.

Em código, a lógica de mover o jogador fica:

```bash
move_player() {
    local nx=$((px + dx)) ny=$((py + dy))
    put_cell "$px" "$py" ' '       # apaga onde estava
    px=$nx; py=$ny
    put_cell "$px" "$py" '#'       # desenha onde está
}
```

Duas operações por movimento, em vez de mil. Isso é render incremental no formato mais cru.

## A solução

O esqueleto do capítulo 2 cresce pra incluir desenho. Aqui vai o trecho relevante (ignorando o que ficou igual):

```bash
W=40
H=20
px=5
py=10

put_cell() {
    tput cup $(($2 + 1)) $(($1 + 1))
    printf '%s' "$3"
}

draw_arena() {
    local i r border
    border='+'
    for ((i=0; i<W; i++)); do border+='-'; done
    border+='+'
    tput cup 0 0 ;        printf '%s' "$border"     # topo
    for ((r=1; r<=H; r++)); do
        tput cup "$r" 0;        printf '|'           # parede esquerda
        tput cup "$r" $((W+1)); printf '|'           # parede direita
    done
    tput cup $((H+1)) 0;  printf '%s' "$border"     # base
}

# Setup
draw_arena
put_cell "$px" "$py" '#'

# Loop principal (do cap 2)
while true; do
    read_input
    # update_world  # próximo capítulo
    # render        # ainda não há nada que mude
    sleep "$TICK"
done
```

Rode. Você vai ver:

```
+----------------------------------------+
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|     #                                  |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
|                                        |
+----------------------------------------+
```

Parece pouco. Não é. Esse é o primeiro instante em que o programa *é uma coisa* em vez de *fazer uma coisa*. Você fechou o ciclo: a lógica do tick gera estado, o estado é desenhado, o desenho persiste. A partir daqui, qualquer mudança é só plugar comportamento.

Vale notar três coisas sobre a `draw_arena`:

- Ela monta a `border` como string concatenada antes de imprimir. Imprimir 42 caracteres num único `printf` é mais rápido (e mais legível) que imprimir 42 vezes. Detalhe que parece bobo, e quando você tem 100 dessas no segundo, parou de ser bobo.
- Os loops `for` em bash usam `(( ... ))` pra aritmética em vez de `[ ... ]`. Isso é uma economia mental: dentro de `(( ))`, você usa C-style (`<`, `==`, `+`) em vez do shell-style (`-lt`, `-eq`, etc.). Use sempre que estiver fazendo conta.
- Não tem `printf '\n'` em lugar nenhum. Cada `tput cup` posiciona o cursor onde precisa, e `printf '%s'` (sem `\n`) escreve sem mover pra próxima linha. Em desenho de UI, você quase nunca quer newline implícita.

## A lição

Se você tirar uma única coisa desse capítulo, tira essa:

> **Faça o mínimo necessário pra refletir a mudança.**

Esse princípio tem um nome em pelo menos três tradições. Em terminais, é *render incremental*. Em GUIs antigas, é *dirty rectangles*. Em frontend moderno, é *virtual DOM diff*. Em backend, é *event sourcing*. Em CRDTs, é *delta sync*. Linguagens diferentes, mesma ideia: o estado todo é grande; a diferença entre dois estados é pequena; só envie/desenhe/persista a diferença.

A versão do princípio que mais te ajuda no dia-a-dia é a primeira: **não redesenhe o que não mudou**. Vale pra UI, vale pra cache invalidation, vale pra mensagens em sistemas distribuídos. Sempre que você se pegar atualizando um campo grande pra mudar uma coisa pequena, pense se não vale separar.

A versão dura desse princípio é onde os bugs moram: como você sabe o que mudou? Você precisa de um *modelo de mudança*. No nosso caso, o modelo é trivial — tem só uma entidade móvel, então a "mudança" é a posição anterior. Em frameworks complexos (React, IDE), o diff é matemática séria. Comece simples, complique quando precisar.

## Exercícios

1. **Marca d'água.** Adicione um `O` num canto fixo da arena, desenhado uma única vez junto com a borda. Não deve sumir nem reaparecer no decorrer do jogo. Onde no código ele é mais natural — dentro de `draw_arena`, depois dela, ou em uma função separada? Defenda.

2. **Pisca-pisca.** Faça o `#` alternar entre `#` e ` ` (apagado) a cada tick. Use uma variável global `tick_count` que incrementa no loop. Reflita: por que isso é uma péssima ideia em jogo de verdade, e em que tipo de jogo seria razoável?

3. **HUD.** Reserve a linha logo abaixo da arena (`tput cup $((H+2)) 0`) pra um texto fixo: `Tempo: --s | WASD: mover | Q: sair`. Como você vai *atualizar* o `--` mais tarde sem reescrever a string toda? Esboce.

---

> Snapshot relevante: `git checkout cap-06` consolida os capítulos 1-6. Esse capítulo cobre a primeira tela visível: bordas + jogador desenhado uma vez, sem movimento ainda.
