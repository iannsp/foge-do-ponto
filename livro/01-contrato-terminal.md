# Capítulo 1 — O contrato com o terminal

> "O terminal não foi feito para jogos. É exatamente por isso que vale fazer um."

## A cena

A ideia surgiu numa tarde qualquer, daquelas em que você está cansado de configurar pipelines e quer construir alguma coisa que se mexa. Um jogo. Pequeno, bobo, no terminal mesmo — sem dependências, sem build system, sem framework. Um quadrado fugindo de um ponto, dentro de um retângulo. Trinta segundos pra explicar a regra, sessenta pra jogar, e você fecha o terminal sentindo que aprendeu alguma coisa.

A primeira pergunta que apareceu, antes de qualquer linha de código, foi simples e desconfortável: **como é que se faz um jogo num lugar que não foi feito pra jogos?**

## O problema

Você precisa de três coisas pra ter um jogo no terminal:

1. **Desenhar uma tela** que muda 20 ou 30 vezes por segundo.
2. **Ler teclas** assim que o usuário aperta — sem esperar o Enter, sem ecoar a letra na tela.
3. **Devolver o terminal limpo** se o programa morrer, crashar, ou for interrompido com Ctrl+C.

Nenhuma das três é coisa que o terminal oferece de presente. O terminal foi desenhado nos anos 70 pra ser uma máquina de escrever inteligente: você digita uma linha, aperta Enter, e o programa lê a linha inteira. O cursor anda da esquerda pra direita, do topo pra baixo. Edição? Backspace apaga o último char. Movimento? Inexistente. Quando o programa termina, o que está na tela fica como ficou.

Pra jogo, você precisa do oposto disso: cada tecla é um evento, o cursor pula pra qualquer lugar da tela, e quando o jogo acaba o terminal volta ao normal como se nada tivesse acontecido.

A boa notícia: o terminal moderno aceita tudo isso. A má: você tem que pedir, com a sintaxe certa, e tem que se lembrar de desfazer no fim.

## Diagnóstico

### Modo canônico vs modo raw

Por padrão, o terminal opera em **modo canônico** (canonical). Isso significa que o sistema operacional segura cada tecla que você digita num buffer, te deixa editar (Backspace, Ctrl+W, etc.), e só entrega tudo pro programa quando você aperta Enter. Pro programa, isso é conveniente: você lê uma linha inteira, processa, segue a vida. Pra um jogo, é morte certa — você não pode esperar Enter pra mover um quadrado.

A alternativa é o **modo raw** (ou `-icanon`, "no canonical"). Nele, cada tecla pressionada chega imediatamente pro programa. Sem buffer, sem edição, sem Enter. Em troca, você assume responsabilidade por interpretar tudo: Backspace vira `\x7f`, Ctrl+C vira `\x03`, e setas viram sequências de três caracteres começando com Escape.

A ferramenta pra trocar entre os dois modos é o `stty`:

```bash
stty -icanon -echo
```

`-icanon` desliga o buffer de linha. `-echo` impede que o terminal mostre na tela o que você digita (o jogo desenha o que quiser, não as letras WASD aparecendo no canto). Os hífens à frente são "desligar" — sem hífen, "ligar". É confuso até você se acostumar.

### A linguagem secreta do terminal: ANSI

O terminal não sabe desenhar formas, mas sabe **interpretar sequências de escape**. Uma sequência de escape é um conjunto de caracteres que começa com o byte `\033` (ESC, 0x1B) e que o terminal interpreta como comando em vez de texto.

Por exemplo:

```bash
printf '\033[10;20H'    # pula o cursor pra linha 10, coluna 20
printf '\033[2J'        # limpa a tela inteira
printf '\033[?25l'      # esconde o cursor
printf '\033[?25h'      # mostra o cursor de novo
printf '\033[31m'       # texto vermelho daqui em diante
printf '\033[0m'        # reseta cores
```

Esses códigos vieram de um padrão antigo (ANSI X3.64, depois ECMA-48) e são suportados por praticamente todo terminal moderno em Linux, macOS e WSL. Você também encontra eles documentados como "VT100 escape codes", em referência ao terminal físico onde nasceram.

A consequência prática: você pode posicionar o cursor em qualquer célula da tela, pintar um caractere ali, e o terminal obedece. Combinando isso com modo raw e um loop apertado, você tem game engine.

### Por que não ncurses?

A pergunta natural é: "mas isso não é exatamente o que `ncurses` faz, e melhor?". É. A `ncurses` é uma biblioteca C que abstrai tudo o que descrevi acima, oferece widgets, lida com terminais bizarros e ainda otimiza o redesenho. É a escolha correta pra qualquer jogo de terminal sério.

Mas eu queria três coisas que ela não dá:

- **Zero dependências.** Você clona o repositório, dá `bash foge-do-ponto.sh`, e funciona. Sem `apt install`, sem `npm install`, sem versão errada de Python.
- **Pedagogia.** A `ncurses` esconde justamente os primitivos que tornam o terminal interessante. Quando você usa `addch()`, perde a chance de entender por que o cursor pula. Pra um livro, isso é tirar a graça.
- **Sentir o limite.** Bash puro é apertado. Você não tem float de verdade, arrays multidimensionais, threads. Cada decisão dói um pouco, e a dor é didática — te força a entender o que o sistema oferece, e o que você está construindo por cima.

Então: bash puro, ANSI direto, sem libraries. É menos prático, mas é mais honesto.

### O cleanup: a parte que ninguém lembra

Existe um problema sutil em mudar o estado do terminal: se o programa morrer com o terminal em modo raw, ele continua em modo raw. Você fica num shell onde apertar uma tecla não aparece, Ctrl+C pode não funcionar, e o cursor está escondido. A solução é fechar o terminal e abrir outro, mas você sentiu o frio na espinha.

A regra de ouro de qualquer programa que muda estado externo:

> **Se você muda estado, registre como reverter antes de mudar.**

Em bash, a ferramenta é o `trap`. Você diz "quando esse processo terminar (por qualquer motivo), execute esse comando". A função registrada roda no `EXIT`, no `INT` (Ctrl+C), no `TERM`, e mesmo se o script bater num `set -e` e morrer.

```bash
STTY_BACKUP=$(stty -g)            # salva configuração atual
trap 'stty "$STTY_BACKUP"' EXIT   # restaura ao sair
stty -icanon -echo                # AGORA pode mexer
```

A ordem importa. Se você fizer `stty -icanon` antes de `trap`, e o script morrer no meio, perdeu. Sempre registre o cleanup primeiro.

## A solução

Juntando tudo, o esqueleto mínimo de um programa que (a) entra em modo raw, (b) lê uma tecla sem Enter, (c) desenha em qualquer lugar da tela, e (d) limpa tudo no fim, fica assim:

```bash
#!/usr/bin/env bash
set -u

cleanup() {
    stty "$STTY_BACKUP" 2>/dev/null
    printf '\033[?25h\033[0m'   # cursor visível, cores resetadas
    clear
}

STTY_BACKUP=$(stty -g)
trap cleanup EXIT INT TERM

stty -icanon -echo
printf '\033[?25l\033[2J'        # esconde cursor, limpa tela
printf '\033[10;20H#'            # desenha # na linha 10, col 20
printf '\033[12;20HAperte uma tecla...'

read -rsn1 k                      # uma tecla, sem Enter
```

Vale destrinchar:

- **`set -u`** trava o script se você usar uma variável não declarada. É o nível mínimo de paranoia que vale ter em qualquer bash não-trivial.
- **`stty -g`** imprime a configuração atual do terminal num formato compacto que o próprio `stty` aceita de volta. É o "save state" do terminal.
- **`trap cleanup EXIT INT TERM`** registra a função pra rodar em três ocasiões: saída normal, Ctrl+C, e SIGTERM. EXIT cobre quase tudo, mas é boa prática listar os outros pra clareza.
- **`read -rsn1 k`** é uma combinação compacta:
  - `-r` desliga interpretação de backslash (você quer o byte cru).
  - `-s` silencia o eco (a tecla não aparece na tela).
  - `-n1` lê exatamente 1 caractere e retorna.
  - `k` é a variável onde o caractere lido vai parar.

Existem alternativas que parecem equivalentes mas não são. `read k` sozinho lê uma linha inteira e espera Enter — você está em modo raw, mas ainda assim o `read` da bash espera. `read -n1 k` lê um caractere mas ecoa na tela. `read -sn1 k` chega perto, mas se o usuário apertar uma sequência que tem `\` (improvável, mas possível em colagens), a bash interpreta. Use sempre os três: `-rsn1`.

Esse esqueleto não é um jogo. É o aperto de mão entre você e o terminal. A partir daqui, qualquer coisa é construir em cima.

## A lição

A cara dessa lição parece ser sobre bash e ANSI. Não é. A lição é sobre **acoplamento com estado externo**.

Sempre que você muda algo que sobrevive ao seu programa — uma configuração de terminal, uma variável de ambiente exportada, um arquivo temporário, uma conexão de banco aberta, uma chave de cache —, três coisas precisam acontecer:

1. **Salvar** o estado anterior, num lugar que você consiga recuperar.
2. **Registrar o desfazer** antes de fazer.
3. **Garantir que o desfazer roda em todos os caminhos de saída**, inclusive falhas, sinais e erros.

O `trap EXIT` da bash é um caso particular do padrão `defer` em Go, do `try/finally` em Python, do `with` (context manager) em Python, do `using` em C# e do RAII em C++. Linguagens diferentes, mesma ideia: **o programa que muda o mundo é responsável por limpar a sujeira, mesmo se morrer no caminho**.

Se você sair desse capítulo sem aprender mais nada, leve isso. Vai usar em todo projeto sério que tocar.

## Exercícios

1. **Cursor maluco.** Adapte o snippet final pra desenhar um `*` numa posição aleatória da tela a cada tecla apertada, até o usuário apertar `q`. Dica: `$RANDOM` te dá um inteiro entre 0 e 32767; use `%` pra reduzir ao tamanho da tela.

2. **Cleanup pra valer.** Modifique o `cleanup` pra também restaurar o cursor mesmo se o `stty` falhar. Como? Inverta a ordem: faça o `printf '\033[?25h'` antes do `stty`, e teste matando o script com `kill -9` (esse não dispara `trap`, é o caso patológico — explique no comentário por que ele não pode ser tratado).

3. **Detector de seta.** As setas do teclado mandam três bytes: `\033`, `[`, e uma letra (`A`, `B`, `C`, `D` para cima, baixo, direita, esquerda). Escreva um snippet que lê uma tecla e imprime "SETA: cima/baixo/direita/esquerda" ou "OUTRA: <char>". Dica: depois de ler `\033`, leia mais 2 bytes. O que pode dar errado se o usuário apertou só Esc?

---

> Snapshot relevante: `git checkout cap-06` consolida os capítulos 1-6 — fim do jogo básico, antes das otimizações de performance. Este capítulo cobre apenas o "aperto de mão" inicial; ele não tem snapshot próprio porque o jogo de verdade começa no cap. 2.
