# Prólogo

> "Pequeno é a única forma honesta de aprender uma coisa nova. Tudo o que se ensina grande já foi pequeno antes."

---

## Aviso sobre o uso de IA

> Este livro foi co-construído com **Claude (Anthropic)** — modelo **Claude Opus 4.7 (1M context)**, identificador `claude-opus-4-7[1m]`, em maio de 2026.
>
> O autor humano dirigiu todas as decisões de produto, design, balanceamento e estrutura. A IA escreveu prosa e código sob direção, rascunhou o livro, automatizou tarefas repetitivas (organização de tags git, geração de PDF, soluções por capítulo) e ajudou na revisão de coerência. Cada commit do repositório está co-assinado com `Co-Authored-By: Claude Opus 4.7 (1M context)`.
>
> O processo de construção — incluindo as iterações, os erros e o aprendizado que vem das duas coisas — foi conduzido por um humano usando IA como ferramenta, não como substituto de julgamento. Os feedbacks reais que apareceram durante o desenvolvimento ("os comandos WASD estão lentos", "tá fácil") estão documentados nos capítulos 7 e 12 como decisões do processo, não construções narrativas.
>
> IA tem limitações conhecidas: pode produzir afirmações imprecisas, código com bugs sutis, ou explicações superficiais quando o assunto é complexo. Os trechos técnicos foram revisados, e o jogo foi de fato jogado e testado durante o desenvolvimento. Ainda assim: **trate este livro como obra co-autoral**, e quando algo parecer estranho, **confirme com fontes adicionais**.

---

## Por que esse jogo

Esse livro é sobre construir um jogo de terminal em bash. Um quadrado fugindo de um ponto, dentro de um retângulo, durante 60 segundos. Visualmente, é a coisa mais modesta que dá pra chamar de jogo. Em código, são 200 linhas. Em conceitos, é um curso.

Eu escolhi esse jogo por três motivos.

**Primeiro:** ele cabe inteiro na cabeça. Você pode segurar o sistema todo na memória de trabalho enquanto modifica qualquer parte. Em projeto pequeno, decisões são óbvias e consequências aparecem no minuto seguinte. Você não fica perdido em arquitetura, em camadas, em frameworks. Você fica olhando pra um quadrado que se mexe ou não se mexe, e a relação entre o que você escreveu e o que você vê é direta. Isso é raro num projeto de software, e é insubstituível como ambiente de aprendizado.

**Segundo:** ele te força a confrontar primitivas. Em bash, com terminal, sem libraries, sem framework, você não consegue evitar pensar em fork de processo, em escape codes, em diferenças entre builtin e externo, em representação de mapa, em latência percebida. Cada decisão é com a primitiva crua na mão. Em uma linguagem mais rica, dezenas dessas decisões já foram tomadas pra você — o que é prático, mas pedagogicamente lento. Bash é onde você sente o chão.

**Terceiro:** ele se completa. Você consegue terminar o projeto. Você ganha do jogo, perde do jogo, manda pra um amigo testar, ouve "tá fácil", ajusta. Esse ciclo curto — fazer, jogar, ajustar — é o motor de aprendizado mais eficiente que existe, e ele depende crucialmente do projeto ser pequeno o suficiente pra fechar.

Se você sair desse livro com nada mais, vai ter feito um jogo. É um piso baixo. O teto está alto.

## Por que bash

Bash não é a linguagem ideal pra fazer jogo. Não tem float nativo, threads, arrays multidimensionais, nem coordenadas de tela. Cada uma dessas ausências, no entanto, é uma decisão de design forçada. Você é obrigado a perguntar: como representar coordenadas? Como medir tempo? Como dormir sem fork? Como fazer pathfinding com array unidimensional? Cada limitação vira pergunta, cada pergunta vira capítulo.

Em uma linguagem que tem tudo pronto, essas perguntas não aparecem — você usa o que existe e segue em frente. Nada errado com isso. É como se você morasse num apartamento mobiliado: prático, rápido, confortável. A pergunta "como fazer uma cama" nunca te ocorre. Bash é morar numa casa vazia. Você precisa de cama, e a primeira pergunta é "o que é uma cama, mesmo?".

Não estou propondo que você use bash pra fazer jogos de verdade. Estou propondo que esse jogo, em bash, te ensina coisas que outras combinações não ensinariam. E que essas coisas vão te servir em qualquer linguagem, em qualquer contexto, enquanto você programar.

Há também o lado prático: bash está em todos os lugares. Linux, macOS, WSL, Termux. Você não precisa instalar nada, configurar nada, decidir versão. Abrir terminal é o setup completo. Em qualquer máquina, em qualquer ano, esse jogo vai rodar. É a forma mais resistente de software portátil que se pode escrever em 2026.

## Pra quem é esse livro

Eu escrevi esse livro pra dev intermediário. A pessoa que sabe programar — em alguma linguagem —, sabe ler bash bem o suficiente pra um script de cinco linhas, mas nunca usou bash pra projeto sério. Provavelmente faz o trabalho dela em Python, JavaScript, Go, Rust ou similar. Está aqui por curiosidade — pra ver como uma linguagem que parece "pequena demais pra programar" se comporta quando você empurra ela.

Não é livro pra aprender programação do zero. Eu assumo que você sabe o que é loop, função, variável, escopo. Não vou explicar `if`. Vou explicar por que `(( ))` em vez de `[ ]`, mas não vou explicar o que é "comparação".

Também não é livro pra programador de bash sênior. Se você usa bash em produção, gerencia infra, escreve scripts complexos diariamente, vai achar várias partes elementares demais. Pode pular o apêndice A, e provavelmente os primeiros três capítulos vão ser cansativos. O ganho começa nos capítulos 5-7, onde decisões aparecem.

O ponto doce é a pessoa que conhece o suficiente pra ler código bash sem se perder, mas nunca foi forçada a se preocupar com latência, fork overhead, render incremental, ou pathfinding. Pra essa pessoa, o livro é um curso compacto.

## Como ler

Cada capítulo é uma decisão. A ordem é cronológica — segue a ordem em que as decisões apareceram quando o jogo foi efetivamente construído. Você pode ler do começo ao fim em sequência, e o livro vai funcionar como narrativa. Você também pode ler capítulo isolado — cada um se sustenta sobre uma ideia central, e tem epígrafe, problema, diagnóstico, solução, lição e exercícios.

A estrutura interna de cada capítulo:

- **Epígrafe.** Uma frase curta que captura a ideia central. Não-essencial; serve pra ancorar memória.
- **A cena.** Um ou dois parágrafos descrevendo o estado em que o capítulo começa. Narrativo, primeira pessoa quando relato a construção, segunda pessoa quando dirijo a você.
- **O problema.** A dor concreta que o capítulo vai endereçar.
- **Diagnóstico.** A análise técnica. Geralmente o trecho mais longo.
- **A solução.** Código + explicação. Pequenos trechos no texto; código completo no repositório.
- **A lição.** O insight transferível pra outros projetos. Generalização do que o capítulo ensinou.
- **Exercícios.** Provocações pra prática. Não são essenciais; sugiro fazer pelo menos um por capítulo se você quiser fixar.

Você pode ignorar exercícios na primeira leitura e voltar depois. Pode pular a "cena" se quiser ir direto ao código. Pode ler só as "lições" como ementa rápida.

A única seção que recomendo não pular é o **diagnóstico**. É lá que decisões ficam visíveis, e é o que separa esse livro de um tutorial linha-a-linha.

## O repositório

Todo o código está em <https://github.com/exemplo/foge-do-ponto>. (Substitua quando publicado de fato.) O repositório tem:

- O `foge-do-ponto.sh` final, com tudo o que o livro construiu.
- O `livro/`, com todos os capítulos em Markdown — você está lendo um arquivo dele agora, possivelmente.
- O `solucoes/`, com soluções dos exercícios organizadas por capítulo (executáveis quando aplicável).
- **Tags git** marcando os marcos reais do desenvolvimento:
  - `cap-06` — fim do "jogo básico" (caps 1-6: setup, loop, render, input, IA heurística, colisão).
  - `cap-10` — fim das "ferramentas avançadas" (caps 7-10: ANSI inline, FIFO sleep, mapa, procgen, BFS).
  - `cap-11-game-feel` — fork do `cap-10` com as melhorias de feel descritas no cap. 11 aplicadas.
  - `cap-12` — fim do "balanceamento" (caps 11-14: ilhas grandes, decisões de design).
  - `desenvolvimento-original` — estado de antes da reorganização do repositório, pra reverência histórica.

Os capítulos 1-6 compartilham uma única tag (`cap-06`) porque o jogo básico foi desenvolvido em fluxo único. Idem 7-10 e 11-14. O capítulo 13 do livro discute essa decisão — o histórico real foi feito em três commits, não em catorze, e ficar honesto sobre isso é parte do conteúdo.

A intenção é que o repositório seja **vivo** — você pode clonar, navegar pelos snapshots reais, modificar, comparar.

## Pré-requisitos

- **Bash 4 ou superior.** Bash 5 é melhor (pra `EPOCHREALTIME`, mencionado no capítulo 7), mas o livro mostra fallback pra bash 4.
- **Terminal moderno.** Praticamente qualquer xterm-compatível dos últimos 20 anos: gnome-terminal, iTerm2, Windows Terminal, Alacritty, kitty, Konsole. Suporta sequências ANSI básicas.
- **`git`.** Pra navegar pelas tags. Não estritamente necessário se você não quiser ver os snapshots.
- **Editor de texto.** Qualquer um. Você não vai escrever muito — vai modificar.

Não há build system. Não há instalador. Não há testes automatizados (você é o teste — joga o jogo). É código primário, do tipo que cabe num USB de 1996.

## O que esse livro não vai te ensinar

Por honestidade:

- Não vai te ensinar bash do zero. Use o apêndice A pra referência rápida e o cap. 1 pra primeiros conceitos, mas não há tutorial básico.
- Não vai te ensinar game design comercial. Esse jogo é mínimo de propósito — pra falar sobre construção, não sobre design.
- Não vai te ensinar gráficos ou áudio. Você vai usar caracteres, cor ANSI básica, e o BEL do terminal. Acabou.
- Não vai te ensinar engenharia em larga escala. 200 linhas de bash não te preparam pra projeto de 200 mil linhas. As primitivas são as mesmas, as práticas escalam — mas a escala em si é outro livro.

O que esse livro **vai** te ensinar é cada uma dessas primitivas (loop, render, input, busca, geração, performance, balance, narrativa de git) em forma compacta, com decisões visíveis. Você sai daqui sabendo pensar em cada uma delas. Aplicar em escala maior é outra disciplina, mas a base é a mesma.

## Sobre o tom

Eu narro em primeira pessoa quando estou contando o que aconteceu durante a construção. Em segunda pessoa quando estou te dirigindo. Tipo: *"Quando o tick chegou a 50 ms, achei que tinha resolvido. Você vai cair nessa armadilha em todo projeto."*

Isso é deliberado. Estou tentando dois efeitos ao mesmo tempo: o relato pessoal te dá contexto e admite falha (eu erre, mostrei o erro, ajustei), e o endereçamento direto te chama pra um diálogo. Se sentir que oscila demais, me perdoe — é tom intencional, não falta de revisão.

Eu também resisto à tentação de citar autoridades a cada parágrafo. Quando uma referência for útil (Steve Swink em *Game Feel*, Weber-Fechner em percepção, ANSI X3.64 em terminal), ela aparece. Senão, fico no concreto: este código, esse problema, essa solução. O livro é sobre fazer, não sobre quem disse.

## A primeira pergunta

Antes de qualquer linha, antes do capítulo 1, eu te peço pra responder uma pergunta pra você mesmo: **por que você está aqui?**

Não precisa ser grandioso. "Curioso sobre bash" basta. "Queria ver alguém fazer um jogo idiota com seriedade ridícula" basta. "Estou de saco cheio do meu projeto atual e quero algo descartável" basta. O ponto não é dar resposta certa; é fazer a pergunta. Tem livro que se lê melhor com motivo na manga.

Eu escrevi com um motivo na manga: queria provar pra mim mesmo que dá pra fazer um curso decente em volta de qualquer coisa, se o "qualquer coisa" for olhado de perto. Esse jogo foi escolhido por sorte; serviria igual com outro. O curso é em volta da maneira de olhar.

Se em algum momento o livro te der vontade de fazer o seu — em outro idioma, sobre outro projeto, com outro tom —, ele te serviu. A coisa toda termina no capítulo 14 te empurrando pra escrever o capítulo 15. Esse é o ponto: o livro é um exemplo, não um destino.

Vamos começar.

---

> *Boa fuga.*
