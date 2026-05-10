# Capítulo 13 — Git como narrativa de decisões

> "O histórico que conta a história importa mais que o histórico que apenas existe. O primeiro é uma narrativa; o segundo é só um log."

## A cena

Você terminou o capítulo 12 com o jogo balanceado e o livro com doze capítulos contando a história. A história existe — em ordem cronológica clara, com cada decisão no seu momento, cada problema apresentado antes da solução. Está num lugar: nas páginas que você escreveu.

Em outro lugar, no mesmo repositório, está o `git log`. Olhe:

```
09b9bd7 feat: ilhas maiores (6x4 a 8x4) para forcar decisao de contorno
0c3f570 feat: ilhas aleatorias + IA com pathfinding BFS
141b7bb feat: jogo de terminal Foge-do-Ponto (versao inicial)
```

Três commits. Cada um implementa um terço do jogo. Pra quem chega novo nesse repositório — você daqui a dois anos, alguém da sua equipe que herda o projeto, um leitor curioso do livro tentando entender — é uma *muralha*. O log mostra o que foi feito, mas não conta a história. As decisões de design (heurística antes de BFS, fork escondido em `tput`, ilhas pequenas insuficientes) sumiram dentro dos diffs. Cada commit é gigante demais pra ser revisado, e o motivo de cada escolha está perdido em código que ninguém vai reler.

Esse capítulo é sobre o que fazer com isso, e por que é mais importante do que parece.

## O problema

Há dois usos completamente diferentes de commits, e a maioria dos times usa o pior.

- **Commit como salvamento.** "Faltou commit, lembra de commitar." Você está protegendo trabalho contra perda. A mensagem é "fix", "wip", "ajustes". A frequência é "quando o editor lembra".
- **Commit como narrativa.** Cada commit responde "o que mudou e por quê", num formato que alguém daqui a dois anos consegue ler sozinho. A mensagem descreve a *decisão*, não a *operação*. A frequência é "quando uma decisão foi tomada".

O primeiro funciona pra trabalho privado, em curto prazo. O segundo é o que separa um repositório que envelhece de um repositório que apodrece.

A pergunta concreta desse capítulo: **o histórico bagunçado dos seus 3 commits gigantes pode virar narrativa de 14 capítulos?**

A resposta é sim, e a operação é menos arriscada do que você teme.

## Diagnóstico

### A mensagem de commit como contrato

Uma mensagem de commit boa funciona como um *resumo executivo* da decisão. Você não precisa ler o diff pra entender o que foi feito; o diff confirma o que a mensagem prometeu.

Mensagem ruim:

```
fix
```

Mensagem média:

```
trocar tput por ansi inline
```

Mensagem boa:

```
perf: trocar tput por ANSI inline pra eliminar fork no hot loop

Cada chamada a tput forka um processo (~3 ms). No game loop a 50 ms,
isso somava ~15 ms de overhead por tick. Substituindo por sequências
ANSI cruas (que printf processa como builtin), o tick fica fiel ao
nominal. Latência percebida cai de ~35 ms pra ~25 ms.
```

A diferença é o **porquê**. A operação é trivial; o motivo é o que vale ser preservado. Daqui a um ano, ninguém precisa entender *como* o ANSI funciona — está no código. Mas alguém precisa entender *por que* foi feito, especialmente se descobrirem que o comportamento de `tput` mudou e considerarem reverter.

A regra de bolso:

> **Descreva a mensagem pra alguém que não viu o diff. Se ela só faz sentido lendo o diff, está incompleta.**

### Reescrita: a ferramenta principal

O comando que importa: `git rebase -i HEAD~N`. *Interactive rebase* abre um editor com os últimos N commits e permite, em cada um:

- **`pick`** — usa como está.
- **`reword`** — mantém o conteúdo, muda a mensagem.
- **`edit`** — para no commit pra você editar o conteúdo (e a mensagem).
- **`squash`** — junta com o anterior em um único commit.
- **`fixup`** — junta com o anterior, descarta a mensagem do atual.
- **`drop`** — deleta o commit.
- **Reordenar linhas** — troca a ordem cronológica.

Junto com `git reset` e `git commit`, isso te dá poder absoluto sobre o histórico que ainda não foi publicado. Você pode quebrar um commit gigante em vários (com `edit` + `reset HEAD~`), juntar dois pequenos relacionados (`squash`), reescrever mensagens em massa (`reword` em todos), e mudar a ordem se isso fizer mais sentido cronológico.

### A regra de quando reescrever

> **Antes de push, reescreva à vontade. Depois de push, requer coordenação.**

Antes de empurrar, o histórico é seu — não há ninguém com referência aos commits antigos. Reescrever é seguro e barato. Depois de empurrar, outras pessoas podem ter ramos baseados nos commits antigos; reescrever invalida esses ramos. Se você for o único que usa o repositório, ainda é OK; se for time, vire negociação.

A maturidade em git aparece nesse momento: a primeira reação não é "não mexa em histórico passado" — é "mexa o quanto for útil enquanto for seu, e fixe quando virar de todos".

### Tags como marcadores de capítulo

Tags são ponteiros nomeados pra commits específicos. Diferente de branches, elas não andam — uma vez setadas, ficam congeladas. Pra projetos que têm versões (`v1.0`, `v1.1`), tags marcam releases. Pra esse livro, tags marcam capítulos:

```bash
git tag cap-06 <commit-do-fim-do-jogo-basico>
git tag cap-10 <commit-do-fim-das-ferramentas-avancadas>
git tag cap-12 <commit-do-jogo-final>
git tag cap-11-game-feel <commit-do-fork-com-feel>
```

O leitor que quiser ver o estado do código no fim das otimizações de performance pode fazer `git checkout cap-10` e ler o `foge-do-ponto.sh` *exatamente como estava lá*. Sem subpastas com snapshots, sem cópias manuais, sem dúvida. O git já guarda; tags só dão nomes.

### O processo de transformar 3 commits em 14

A operação concreta pra esse projeto, em alto nível:

1. **Voltar ao primeiro commit** (`git checkout --detach 141b7bb`) e identificar, dentro do diff dele, os "marcos" que correspondem a capítulos 1-6 do livro: setup terminal, game loop, primeiro frame, input, IA, colisão.
2. **Recriar a história desses marcos** com `git reset --soft HEAD~1` pra "soltar" o commit gigante de volta no índice, depois fazer `git add` parcial e `git commit` várias vezes — um commit por marco, com mensagem que descreve a decisão.
3. **Repetir pros commits 2 e 3**, decompondo cada um nos capítulos 7-12.
4. **Aplicar tags compactas** (`cap-06`, `cap-10`, `cap-11-game-feel`, `cap-12`) nos commits que representam marcos reais do desenvolvimento — não uma tag por capítulo, porque o histórico foi feito em poucos commits grandes.
5. **Force-push** (se já tiver pushado) com aviso pra qualquer colaborador, ou simplesmente push se for repo solo.

A versão prática é mais bagunçada — você descobre que alguns "capítulos" só fazem sentido juntos, ou que um capítulo deveria estar dividido em dois. O processo iterativo é parte da clareza, não defeito.

Custo total: algumas horas pra um projeto pequeno como esse. Pagamento: histórico legível pelos próximos anos.

### O que se ganha além de organização

Reescrever o próprio histórico tem um efeito colateral notável: **te força a revisar suas decisões de design**. Quando você abre um commit antigo pra rewordar a mensagem, é obrigado a relembrar *por que* fez aquilo. Algumas vezes você descobre que a razão era ruim, ou que duas decisões estavam emaranhadas e mereciam ser separadas. O processo de "limpar histórico" vira *processo de auto-revisão*, e auto-revisão é mais difícil de fazer em qualquer outro contexto — o histórico organizado pela cronologia força você a confrontar cada momento isoladamente, sem o conforto do "tá tudo lá".

Essa é a lição-chave do capítulo, e vale repetir:

> **Revisar seu próprio histórico, com calma e em ordem, é a melhor revisão de design que existe — porque é a única em que o autor está fazendo as perguntas.**

## A solução

Não há código nesse capítulo, há protocolo. O fluxo proposto pra projetos novos a partir de hoje:

```
1. Cada commit responde "o que mudou e por quê", numa mensagem que se sustenta sem o diff.
2. Cada commit é uma decisão atômica. Se você descreveria duas decisões em frases independentes, faça dois commits.
3. Antes de push, rebase interativo pra polir mensagens, ordem e granularidade.
4. Tags em momentos importantes (releases, marcos de aprendizado, antes/depois de mudanças grandes).
5. Quando o histórico estiver ficando grande, releia. Trate como editor lendo manuscrito: o que sobra? O que falta? O que está em ordem errada?
```

Pra esse projeto específico, a decisão final foi *não* fabricar 14 estados intermediários — o histórico real teve 3 commits gigantes e ficar honesto sobre isso é parte do conteúdo. Tags compactas registram os marcos reais (`cap-06`, `cap-10`, `cap-11-game-feel`, `cap-12`); o leitor que quiser granularidade tem o livro inteiro como mapa narrativo.

## A lição

Três lições, em ordem de importância subjetiva crescente:

> **Mensagem de commit é a melhor documentação que você nunca vai escrever em outro lugar.**

Você não vai escrever README atualizado a cada feature. Não vai manter ADR (architectural decision records) pra cada decisão. Não vai documentar a thread Slack onde o trade-off foi negociado. Mas vai escrever a mensagem de commit, e ela vai ficar lá. Faz ela valer a pena.

> **Reescrever histórico antes de push não é trapaça — é editoração.**

A confusão sobre reescrever histórico (`git rebase -i`, `git push --force`) vem do medo de "perder dados" ou "mentir sobre o que aconteceu". Antes de push, ninguém viu o histórico ainda; reescrever é o equivalente a editar um rascunho antes de publicar. Depois de push, é como mexer num livro que já tá nas livrarias — só com bom motivo e aviso prévio. As duas operações são diferentes, e tratar a primeira como a segunda é desperdiçar a oportunidade de produzir um histórico decente.

> **Histórico legível é capital institucional. Histórico bagunçado é dívida silenciosa.**

Não é hipérbole. Em todo time que sobrevive a uma rotação de pessoas, a qualidade do histórico determina diretamente quanto contexto se perde. "Por que a gente fez isso?" sem resposta no histórico vira "deve ter sido por algum motivo, vamos manter assim por garantia". Cada uma dessas decisões de "manter por garantia" é uma camada de geleia em cima do código. Em 5 anos, o sistema é todo geleia. Você previne investindo nas mensagens de commit *antes* delas viraram manuscrito ilegível.

A versão crua pra colar na parede:

> **Cada commit é uma carta pra você do futuro. Escreva pensando em quem ele vai ser.**

## Exercícios

1. **Audite seu próprio histórico.** Em um projeto seu de últimos 3 meses, conte: quantos commits têm "fix", "wip", "stuff", "minor", "asdf"? Identifique 3 que claramente deveriam ter mensagem melhor. Se você fosse contratado em 2027 e abrisse esse repo, o que perderia em informação?

2. **Reverse engineer.** Pega um commit gigante (>500 linhas alteradas) do seu histórico recente. Lê e tenta decompor mentalmente em "decisões". Quantas decisões cabem ali? Cada uma merecia commit separado? Se sim, qual a regra que você teria usado pra dividir naquele momento?

3. **Faça a transformação.** Escolhe um branch ainda não publicado e usa `git rebase -i` pra: (a) reescrever todas as mensagens com formato `tipo: o quê + por quê`, (b) juntar commits de "fix" em commits anteriores via `fixup`, (c) reordenar pra que a história faça sentido cronológico. Anota: quanto tempo levou? Que ganho subjetivo você teve sobre o histórico?

---

> Snapshot relevante: `git checkout cap-12` (mesmo do cap. 12). Esse capítulo discute o processo de reescrita; ele mesmo virou exemplo do que ensina — o repositório usa **tags compactas** (`cap-06`, `cap-10`, `cap-11-game-feel`, `cap-12`, `desenvolvimento-original`) em vez de uma tag por capítulo, porque o histórico real foi feito em três commits gigantes. Honestidade sobre cronologia derrota promessa de granularidade.
