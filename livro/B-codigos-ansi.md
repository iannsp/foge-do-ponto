# Apêndice B — Códigos ANSI de referência rápida

> O alfabeto secreto dos terminais. Tudo o que você precisa pra desenhar com `printf`.

## Como ler

Toda sequência ANSI começa com `\033` (ESC, 0x1B), seguido por `[` (CSI — *Control Sequence Introducer*), parâmetros, e uma letra final que indica a operação.

Em bash, escreva com `printf`:

```bash
printf '\033[2J'                # limpa tela
printf '\033[10;5H'             # move cursor pra linha 10, coluna 5
printf '\033[31mTexto\033[0m'   # texto vermelho, depois reseta
```

`echo -e` também interpreta `\033`, mas `printf` é mais previsível e portátil.

## Cursor

Coordenadas ANSI são **1-indexed**: linha 1 é o topo, coluna 1 é a esquerda.

```
\033[H                          → home (1,1)
\033[L;CH                       → posiciona em linha L, coluna C
\033[L;Cf                       → idem (forma alternativa, igual)

\033[Nf, \033[Nb, \033[Nl, \033[Nr   → mover N posições; ver abaixo
\033[NA   → cursor sobe N linhas (default 1)
\033[NB   → cursor desce N linhas
\033[NC   → cursor avança N colunas
\033[ND   → cursor recua N colunas

\033[NE   → desce N linhas, vai pra coluna 1
\033[NF   → sobe N linhas, vai pra coluna 1

\033[NG   → vai pra coluna N (mesma linha)

\033[s    → salva posição atual do cursor
\033[u    → restaura posição salva

\033[?25l → esconde cursor
\033[?25h → mostra cursor
```

**Truque do livro:** o jogo posiciona com `\033[L;CH` direto via `printf`, em vez de chamar `tput cup`. `tput` forka; `printf` é builtin.

## Tela

```
\033[2J   → limpa toda a tela
\033[1J   → limpa do início até o cursor
\033[0J   → limpa do cursor até o fim (default)
\033[2K   → limpa toda a linha atual
\033[1K   → limpa início da linha até o cursor
\033[0K   → limpa cursor até fim da linha
```

Combinação útil pra começar do zero:

```bash
printf '\033[2J\033[H'          # limpa tela e move pra (1,1)
```

## Cores: foreground

```
\033[30m  → preto
\033[31m  → vermelho
\033[32m  → verde
\033[33m  → amarelo
\033[34m  → azul
\033[35m  → magenta
\033[36m  → ciano
\033[37m  → branco
\033[39m  → reseta pra default
```

## Cores: background

```
\033[40m–\033[47m   → backgrounds correspondentes
\033[49m            → background default
```

## Cores brilhantes (8 + 8)

```
\033[90m–\033[97m   → foregrounds brilhantes
\033[100m–\033[107m → backgrounds brilhantes
```

## Cores 256 (xterm-256)

```
\033[38;5;Nm        → foreground cor N (0-255)
\033[48;5;Nm        → background cor N (0-255)
```

Convenção das cores:
- 0-15: cores básicas + brilhantes
- 16-231: cubo 6×6×6 RGB
- 232-255: cinzas

## Cores RGB true-color (24 bits)

```
\033[38;2;R;G;Bm    → foreground RGB
\033[48;2;R;G;Bm    → background RGB
```

Suportado em terminais modernos (xterm-256color e similares). R, G, B são 0-255.

```bash
printf '\033[38;2;255;128;0mLaranja\033[0m'
```

## Atributos de texto

```
\033[0m   → reseta tudo
\033[1m   → negrito (ou cor "brilhante" em alguns terminais)
\033[2m   → escurecido (dim)
\033[3m   → itálico (suporte variável)
\033[4m   → sublinhado
\033[5m   → blink (geralmente desativado em terminais modernos)
\033[7m   → vídeo invertido
\033[8m   → oculto (texto não aparece, pra senha)
\033[9m   → tachado

\033[22m  → reseta negrito/dim
\033[23m  → reseta itálico
\033[24m  → reseta sublinhado
\033[27m  → reseta inversão
```

## Combinando atributos

Múltiplos parâmetros separados por `;`:

```bash
printf '\033[1;31;43mTexto\033[0m'   # negrito, vermelho, fundo amarelo
```

## Outros úteis

```
\033[?1049h         → entra em "alternate screen" (tela inteira, restaurada na saída)
\033[?1049l         → sai de alternate screen
\033[?7h            → ativa autowrap (cursor pula linha ao chegar na borda)
\033[?7l            → desativa autowrap
\007                → BEL (beep, ou pisca dependendo do terminal)
\033c               → reset completo do terminal (raro, pode borrar histórico)
```

## Sequências de teclado (chegam pelo `read`)

Quando você lê tecla com `read`, algumas teclas mandam **mais de um byte**. Isso vira ambiguidade em modo raw.

```
Setas
  ↑   \033[A
  ↓   \033[B
  →   \033[C
  ←   \033[D

Function keys (geral; varia por terminal)
  F1  \033OP
  F2  \033OQ
  ...

Home/End/PgUp/PgDn (xterm)
  Home    \033[H ou \033[1~
  End     \033[F ou \033[4~
  PgUp    \033[5~
  PgDn    \033[6~

Ins/Del
  Insert  \033[2~
  Delete  \033[3~

Backspace          \x7f (127) — geralmente
Enter              \r ou \n
Tab                \t
Esc                \033 (sozinho — mas pode ser início de sequência)
```

A ambiguidade do `Esc`: o byte `\033` aparece sozinho (Esc puro) **ou** como início de sequência (seta, F-key, etc.). Pra distinguir, leia `\033` e em seguida tente ler mais 1-2 bytes com timeout muito curto. Se chegou, é sequência. Se timeout, é Esc puro.

## Ler tamanho do terminal

```bash
LINES=$(tput lines)
COLS=$(tput cols)
```

(Esse caso vale fork — só roda no setup.) Alternativa via stty:

```bash
read LINES COLS < <(stty size)
```

## Detecção de capacidades

```bash
# Suporta 256 cores?
[ "$(tput colors 2>/dev/null)" -ge 256 ] && echo "256-colors"

# Suporta cor de qualquer forma?
[ "$(tput colors 2>/dev/null)" -gt 0 ] && echo "color"
```

Pra portabilidade real, use as capabilities do `terminfo` via `tput`. Mas pra terminais modernos (último 20 anos), você pode assumir suporte ANSI básico e cores 8+8 sem checagem.

## Receitas usadas no livro

### Posicionar e desenhar

```bash
put_cell() { printf '\033[%d;%dH%s' $(($2 + 2)) $(($1 + 2)) "$3"; }
```

### Limpar tela e esconder cursor

```bash
printf '\033[?25l\033[2J\033[H'
```

### Restaurar terminal no fim

```bash
printf '\033[?25h\033[0m'
```

### HUD com cor escalada

```bash
local color='\033[0m'
(( remaining <= 10 )) && color='\033[33m'      # amarelo
(( remaining <= 5 ))  && color='\033[31m'      # vermelho
printf '%bTempo: %2ds\033[0m' "$color" "$remaining"
```

### Beep

```bash
printf '\a'
```

(Ou `\007`, equivalente.)

## Ferramenta de exploração

Pra ver as sequências que seu terminal envia, rode `cat -v` e aperte teclas — você vê os bytes literais (`^[` é o `\033`).

```bash
cat -v
# aperte tecla, veja sequência
# Ctrl+C pra sair
```

Útil quando você se pergunta "qual é o código que essa tecla manda?".

## Limites a saber

- **`echo` em alguns shells** não interpreta `\033`. `printf` interpreta sempre. Sempre `printf`.
- **Tela "alternate"** (`\033[?1049h`) é elegante — quando o programa sai, o terminal volta exatamente como estava antes. Não usei no livro pra manter simplicidade, mas é um upgrade de polish trivial.
- **Itálico** (`\033[3m`) e **blink** (`\033[5m`) têm suporte irregular. Não dependa em produção.
- **Cores 256** funcionam em quase tudo. Cores RGB true-color funcionam em terminais modernos (~2018+), mas não em todos. Se quiser portar pra terminais antigos, use 256.
