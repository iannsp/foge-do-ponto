# Capítulo 14 — Pra onde ir agora

> "Terminado é mais valioso que perfeito. Terminado-e-publicado é mais valioso que terminado-e-guardado. Terminado-e-iterado é mais valioso que tudo."

## A cena

O jogo está pronto. O livro está pronto. Você fechou treze capítulos descrevendo treze decisões — terminal, loop, frame, input, IA, colisão, performance, mapa, procgen, BFS, feel, design, git. O projeto é uma cápsula de quatro mil linhas de prosa em volta de duzentas linhas de bash.

E você ainda tem energia. A pergunta natural — a única boa pergunta com que se acaba projeto — é: *e agora?*

Esse capítulo é uma resposta em três níveis. **Dentro do bash**: o que dá pra continuar fazendo no próprio jogo, com as ferramentas que você já tem. **Além do bash**: o que esse projeto vira em outra linguagem, e o que você aprende portando. **Além do jogo**: o que dessas duzentas linhas você vai usar em outro lugar.

A última é a mais importante. Vou deixar pro final.

## O problema

Extensões são fáceis de listar e difíceis de escolher. Toda lista honesta de "ideias pra o próximo passo" tem mais ideia do que tempo de implementação. Você pode passar três meses adicionando features e voltar pro projeto não estar mais terminado.

Os critérios que importam pra decidir vão na ordem:

1. **Quanto te ensina pelo tempo gasto.** Extensão que te ensina técnica nova é cara em horas e barata em ROI. Extensão que repete coisa que você já sabe é o oposto.
2. **Encaixe com o que existe.** Extensão que cabe na arquitetura atual em 50 linhas é feita num final de semana. Extensão que exige reescrita parcial é cilada disfarçada.
3. **Transferibilidade.** Extensão cuja técnica serve pra próximos projetos vale mais que extensão que só faz esse projeto melhor.
4. **Risco de quebrar.** Algumas extensões são reversíveis; outras puxam tapete e você não consegue voltar pro estado anterior. Comece pelas reversíveis.

Esse capítulo é um catálogo curto e curado, ordenado por essas quatro lentes.

## Diagnóstico

### Dentro do bash: extensões que cabem

Cinco extensões que valem o trabalho, em ordem aproximada de retorno:

**1. High scores persistentes.** Salvar o tempo de cada vitória num arquivo (`~/.foge_scores` ou similar) e exibir top 5 ao iniciar. Em bash, isso é `printf "%s\n" "$(date +%F)\t$elapsed" >> "$file"` no fim da partida e `sort -t$'\t' -k2n "$file" | head -5` na entrada. Uma hora de trabalho. Te ensina I/O em bash, sort com colunas, e como persistir estado mínimo entre execuções. Encaixa em quatro linhas no `cleanup` e três no setup. Reversível.

**2. Tela de menu.** Antes do jogo, um menu com `[J]ogar  [D]ificuldade  [H]igh scores  [S]air`. Aparenta ser tela diferente, mas é só *outro* loop com seleção. Você usa as mesmas primitivas — render incremental, input não-bloqueante, escape codes — pra desenhar opções e ler tecla. Te ensina máquinas de estado em bash sem virar projeto novo: o programa principal vira `state="menu"; while true; do call_state; done`. Útil em qualquer ferramenta CLI interativa.

**3. Múltiplos inimigos.** A função `move_enemy` vira `move_enemy(idx)`, e `ex`/`ey` viram arrays `EX[i]`/`EY[i]`. Cada inimigo roda BFS uma vez por movimento. Custo: BFS × N inimigos. Em arena 40×20, dois inimigos cabem em 60 ms; três fica apertado. Te ensina a generalizar de "um" pra "vários" — uma das transições mais comuns em qualquer projeto que cresce. O equilíbrio quebra fácil; é também onde você aprende a ajustar `ENEMY_COOLDOWN` por inimigo, ou a alternar quem move por tick.

**4. Sistema de replay.** Grave todos os inputs do jogador num arquivo durante a partida. Pra reproduzir, leia do arquivo em vez do `read`. Te força a perceber **todo** o não-determinismo do jogo: o `RANDOM` dos sorteios, o `EPOCHREALTIME` do tick, a ordem do drain de input. Pra replay funcionar, você precisa fixar a seed do RNG (`RANDOM=$seed`) e gravar o seed junto. Conceito poderoso — replay é debugger pra eventos raros, é demo gravada, é validação de determinismo. Custo: meia tarde se você fizer determinístico desde o começo, dia inteiro se for retrofit.

**5. Geração procedural mais elaborada.** O sample-and-reject do capítulo 9 é a porta de entrada de uma área enorme — *cellular automata* (geração orgânica), *drunkard's walk* (cavernas), *BSP trees* (dungeons retangulares), *Voronoi diagrams* (regiões), *L-systems* (vegetação). Cada uma cabe em ~50 linhas extras e produz mapas com personalidades completamente diferentes. Te ensina técnica que é diretamente aplicável fora de jogos — *layout generation* em UI, *test data generation* em backend, *floor planning* em arquitetura algorítmica.

### O que **não** fazer dentro do bash

Resista a:

- **Multiplayer em rede via netcat.** Bash sem async/threads não é o lugar pra coordenar dois jogadores em tempo real. Vai funcionar 80% do tempo e os 20% restantes vão ser uma masterclass em deadlock que custa mais do que ensina. Faz noutra linguagem.
- **Áudio "real".** O `\a` (BEL) que você usou no capítulo 11 é o teto do que o terminal te dá. Tentar mais que isso (samples, tracker music) é pelejar contra o meio.
- **Timing sub-tick suave.** Bash não tem precisão pra sub-frame timing. Animações fluidas saem em outras linguagens.

Saber o que **não** vale tentar em bash é parte do que esse livro te deu. As três acima são onde isso cobra.

### Além do bash: portar como exercício

Portar o jogo é uma das melhores formas de **descobrir o que era da linguagem e o que era do problema**.

**Python.** O port mais natural. Game loop, escape codes, `os.read` pra input não-bloqueante (com `termios.tcsetattr` pra raw mode), `time.sleep`. O que era difícil em bash fica trivial — arrays multi-dimensionais, list comprehension, dataclasses pra estado. O que era trivial em bash fica idiomático em Python — substituição de processo, signals, manipulação de string. Você descobre que cerca de metade do esforço do livro estava lutando com primitivas que outras linguagens te dão de graça. Útil pra calibrar gosto.

**Go.** A goroutine muda o game loop **fundamentalmente**. Você pode ter goroutine de input, goroutine de render, goroutine de BFS, comunicando via channels. O loop principal vira coordenador. BFS pode rodar em background sem bloquear o tick. Latência cai pra micro-segundos. Te ensina concorrência num caso onde concorrência *importa* — input não pode bloquear render que não pode bloquear lógica. Difícil de fazer certo, fácil de fazer errado. Sai daqui sabendo o que é race condition na prática.

**Rust.** Performance "só por estar lá" — BFS de 30 ms em bash vira BFS de 30 µs em Rust, sem otimizar nada. Mais interessante pedagogicamente é o que o borrow checker te força a explicitar: ownership do estado do mundo, borrows do BFS sobre o mapa, lifetime dos cursores. A coisa que era invisível em bash (quem é dono de quê?) vira primeira pergunta. Você sai falando em "lifetime" em código que não usa lifetime explícito.

**Qualquer linguagem com `ncurses`.** Substitua escape codes manuais por chamadas de biblioteca. Você descobre quanto controle tinha (e deve agora abrir mão), e quanta plataforma a `ncurses` cobre que você tinha ignorado (terminais bizarros, redimensionamento, cores 256). É um exercício pequeno (transcrever) que ensina o que a abstração tira e o que dá em troca. *Sempre* faça pelo menos um projeto real direto na primitiva, antes de adotar uma biblioteca pra ela. Você nunca mais usa a biblioteca da mesma forma.

### Além do jogo: o que vai sobrar

Aqui está a parte que importa.

Esse jogo é descartável. Em três anos, ninguém vai se lembrar dele, talvez nem você. Mas as **técnicas** que ele te exigiu praticar são vitalícias:

- **Render incremental** vai aparecer em qualquer UI que você fizer — diff de virtual DOM, dirty rectangles, double buffering, idempotência de updates em distribuídos.
- **Tick loop com input não-bloqueante** vira arquitetura de qualquer sistema reativo — game, watchdog, daemon, hot-reload, polling de fila.
- **Mapa como dado** vira separation of code and data em qualquer projeto que cresce — config externa, route tables, FSMs declarativas, permissões matriciais.
- **Sample-and-reject** vira gerador de qualquer coisa com restrições — fixtures de teste, simulações Monte Carlo, geradores de senha, layouts.
- **BFS com índice linear** vira pathfinding em GIS, propagação em circuitos, simulação celular.
- **Trust the algorithm** (não re-checar invariante já garantida por baixo) vira disciplina de camadas em qualquer software com mais de uma camada.
- **Reescrita de histórico** vira hábito profissional — toda mensagem de commit que você escrever depois desse livro vai ser um pouco melhor.

A lista pode parecer otimismo de fim de livro. Não é. Cada uma dessas apareceu **com problema concreto, solução concreta, código concreto**. Quando o próximo problema da sua vida puder ser frame em um desses moldes, a solução vai aparecer mais rápido.

> **O próximo "jogo" provavelmente não vai ser jogo. Mas vai ter loop, vai ter estado, vai ter render, vai ter eventos. As primitivas se reusam.**

## A solução

Não há código nesse capítulo. Há protocolo:

1. **Escolha uma das extensões dentro do bash.** Implementa, comita, joga. Não comece duas; termine uma.
2. **Porta pra uma das três linguagens (Python/Go/Rust).** Anota o que ficou mais fácil, o que ficou mais difícil, o que você só notou portando.
3. **Em três meses, abre um projeto novo (não jogo) onde você reusa pelo menos duas técnicas desse livro.** Quando reusar, lembra que aprendeu aqui.

Esse é o teste de transferibilidade. O livro vale o que ele te dá pra usar **fora dele**.

## A lição

Três fechamentos:

> **Terminado é mais valioso que perfeito. Terminado-e-publicado é mais valioso que terminado-e-guardado. Terminado-e-iterado é mais valioso que terminado-e-esquecido.**

Você acaba de fazer "terminado-e-publicado" — repositório com código completo, livro narrado em ordem, decisões registradas. O próximo passo natural é "terminado-e-iterado": uma extensão pequena, um leitor reagindo, uma melhoria. Resista à tentação de só seguir em frente. Pequenas iterações sobre projeto terminado constroem hábito que projetos novos não constroem.

> **Linguagem importa menos do que se pensa e mais do que se admite.**

Esse jogo cabe em qualquer linguagem. Esse livro também. Mas algumas decisões só apareceram porque eram bash — o fork escondido em `tput`, o truque do FIFO pra `read -t`, a luta com `${VAR[$i]+x}`. Em outra linguagem, outras decisões teriam aparecido. **Linguagens diferentes te ensinam coisas diferentes.** Ter feito em bash significa que você aprendeu *certas coisas em particular*; mude a linguagem e mude o conjunto. Quanto mais conjuntos, melhor a calibração.

> **O que sobra do projeto não é o projeto. São as primitivas, os reflexos, as anedotas usáveis em outros contextos.**

Em três anos, alguém vai te perguntar "como você lida com latência percebida em UI?" — e você vai contar a história do `tput`. Vai te perguntar "como gerar dados de teste sem batidas?" — e você vai contar do sample-and-reject. Vai te perguntar "como organizar histórico de git?" — e você vai contar do exercício de transformar três commits em quatorze.

A história é o aprendizado virando memória virando vocabulário. **Esse livro não te ensinou bash. Te ensinou histórias que você vai contar.**

Boa fuga.

## Exercícios (provocações)

1. **Escolhe uma extensão de cada lista.** Uma dentro do bash. Uma além do bash. Uma além do jogo (técnica reusada em projeto novo). Define um prazo pra cada uma. Vai. Reporta no leitor — pra você mesmo, daqui a um mês — o que aconteceu.

2. **Audita esse livro.** Em qualquer capítulo do 1 ao 13, marca as três coisas que você aprendeu *de fato* (vai usar em outro projeto), as três que pareciam interessantes mas vão ficar no shelf, e as três que você discorda. Mande a auditoria pra alguém. Receber discordância dela é onde o aprendizado acontece duas vezes.

3. **Escreva o capítulo 15.** O capítulo que falta. Pode ser sobre o que esse livro deixou de fora, sobre uma extensão que você implementou, sobre um conceito que tocou de raspão e merecia mais. Mil palavras é o suficiente. Publica em algum lugar que outras pessoas vão ler. O exercício de *escrever sobre o que aprendeu* fixa mais do que ler dez livros.

---

> Snapshot relevante: `git checkout cap-12` (mesmo do cap. 12 — esse capítulo não introduz código novo no jogo). Cobertura: catálogo de extensões dentro/além/sobre. O conteúdo é a prática de escolher o que vem a seguir.

---

*— Fim.*

> *"Boa fuga."*
