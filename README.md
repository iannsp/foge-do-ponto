# Foge do Ponto

> Um quadrado fugindo de um ponto, num retângulo. Em bash, no terminal. 60 segundos pra sobreviver.

```
+----------------------------------------+
|                                        |
|              @@                        |
|              @@                        |
|                                        |
|                                        |
|     #                                  |
|                              @@@       |
|                              @@@       |
|                              @@@       |
|                                        |
|                                  o     |
|                                        |
|                                        |
+----------------------------------------+
Tempo: 47s  |  WASD: mover  |  Q: sair
```

## O que é

Esse repositório contém:

- **`foge-do-ponto.sh`** — o jogo, em bash puro, sem dependências.
- **`livro/`** — um livro de 15 capítulos + 4 apêndices (~36 mil palavras, ~133 páginas em PDF) que conta como o jogo foi construído, decisão por decisão. Cobre game loop, render incremental, input não-bloqueante, IA heurística, geração procedural com restrições, BFS pathfinding, profiling de performance, game feel, balanceamento, e narrativa de git como documentação viva.
- **`solucoes/`** — soluções dos exercícios de cada capítulo, organizadas em pastas (`cap-01/` a `cap-14/`), com scripts standalone executáveis nos primeiros capítulos.
- **`foge-do-ponto.pdf`** — versão em PDF do livro (gerada via `pandoc + xelatex`).

## Como rodar

```bash
chmod +x foge-do-ponto.sh
./foge-do-ponto.sh
```

Controles: **WASD** pra mover, **Q** pra sair. Você é `#`. Foge de `o`. Não pisa em `@`. Sobreviva 60 segundos pra ganhar.

## Requisitos

- **Bash 4 ou superior** (5+ recomendado pra `EPOCHREALTIME`).
- **Terminal moderno** com suporte ANSI (xterm-compatível).
- **Sistema operacional:** Linux, macOS, WSL no Windows, Termux no Android. Veja `livro/C-setup-multiplataforma.md` pra detalhes.

## Estrutura do repositório

```
foge-do-ponto/
├── foge-do-ponto.sh        # o jogo
├── foge-do-ponto.pdf       # livro em PDF
├── README.md               # este arquivo
├── livro/                  # capítulos do livro em Markdown
│   ├── 00-prologo.md
│   ├── 01-contrato-terminal.md
│   ├── ... (até 14-pra-onde-ir-agora.md)
│   ├── A-cheatsheet-bash.md
│   ├── B-codigos-ansi.md
│   ├── C-setup-multiplataforma.md
│   └── D-exercicios-solucoes.md
└── solucoes/               # soluções por capítulo
    ├── cap-01/
    │   ├── README.md
    │   ├── 01-cursor-maluco.sh
    │   ├── 02-cleanup-robusto.sh
    │   └── 03-detector-seta.sh
    ├── cap-02/             # ... (similarmente)
    └── cap-NN/             # 14 pastas no total
```

## Tags importantes

| Tag | Aponta pra | Estado |
|---|---|---|
| `desenvolvimento-original` | commit pré-organização | Estado de antes da reestruturação do repo. |
| `cap-06` | jogo básico | Fim dos capítulos 1-6 — game loop, render, input, IA heurística, colisão. |
| `cap-10` | ferramentas avançadas | Fim dos capítulos 7-10 — performance, mapa, procgen, BFS. |
| `cap-11-game-feel` | fork de cap-10 | Estado com as melhorias de feel descritas no cap. 11 aplicadas. |
| `cap-12` | jogo final | Estado final no main — ilhas grandes (caps 11-14). |

Pra ver o jogo no estado de qualquer um desses marcos:

```bash
git checkout cap-06
./foge-do-ponto.sh
git checkout main
```

O livro discute por que existem só esses marcos, e não uma tag por capítulo, no cap. 13 ("Git como narrativa de decisões").

## Como gerar o PDF

```bash
# Concatenar capítulos
cd livro
cat 00-prologo.md > /tmp/foge-livro.md
echo '\mainmatter' >> /tmp/foge-livro.md
for f in 01-*.md 02-*.md 03-*.md 04-*.md 05-*.md 06-*.md 07-*.md \
         08-*.md 09-*.md 10-*.md 11-*.md 12-*.md 13-*.md 14-*.md; do
    cat "$f" >> /tmp/foge-livro.md
done
echo '\appendix' >> /tmp/foge-livro.md
for f in A-*.md B-*.md C-*.md D-*.md; do
    cat "$f" >> /tmp/foge-livro.md
done

# Gerar PDF
cd ..
pandoc /tmp/foge-livro.md \
  -f markdown+raw_tex --pdf-engine=xelatex \
  --toc --toc-depth=2 \
  -V documentclass=book -V classoption=oneside \
  -V papersize=a4 -V geometry='a4paper,margin=2.5cm' \
  -V mainfont='TeX Gyre Pagella' -V monofont='DejaVu Sans Mono' \
  -V fontsize=11pt --highlight-style=tango \
  --metadata title='Foge do Ponto' --metadata author='Ivo' \
  -o foge-do-ponto.pdf
```

Requer `pandoc`, `xelatex`, e fontes TeX Gyre + DejaVu Sans Mono. Em Ubuntu/Debian:

```bash
sudo apt install pandoc texlive-xetex texlive-fonts-extra fonts-dejavu
```

## Sobre o uso de IA na construção

Esse projeto foi co-construído com **Claude (Anthropic)** — modelo **Claude Opus 4.7 (1M context)**, identificador `claude-opus-4-7[1m]`, em maio de 2026.

A divisão de trabalho:

- **Humano (Ivo)** — todas as decisões de produto e design: qual jogo fazer, quais features incluir, ajustes de balanceamento, mudança de tamanho das ilhas, formato e estrutura do livro, decisões de organização do repositório, revisões e correções de rumo. Em vários momentos do desenvolvimento, feedback como "os comandos WASD estão lentos" e "tá fácil" guiou as iterações — esse feedback humano está documentado nos capítulos 7 e 12 como decisões reais do processo.
- **Claude** — implementação dos snippets de código sob direção, rascunho dos textos do livro, automação de tarefas repetitivas (organização de tags git, geração de soluções por capítulo, conversão pra PDF), checagem de coerência. Cada commit do projeto é co-assinado com `Co-Authored-By: Claude Opus 4.7 (1M context)`.

O conteúdo do livro reflete decisões reais tomadas durante a construção do jogo. O processo de desenvolvimento — incluindo as iterações, os erros, e o aprendizado que vem das duas coisas — foi conduzido por um humano usando IA como ferramenta de trabalho, não substituindo o julgamento.

A IA tem limitações conhecidas: pode produzir afirmações imprecisas, código com bugs sutis, ou explicações superficiais quando o assunto é complexo. Os trechos técnicos foram revisados, e o jogo foi de fato jogado e testado durante o desenvolvimento. Ainda assim, leitor: trate o livro como obra co-autoral, não como autoridade. Quando algo parecer estranho, **confirme com fontes adicionais**.

## Licença

(Defina como preferir: MIT, CC-BY, Apache 2.0, ou outra. Por padrão, sem declaração explícita, o conteúdo é "all rights reserved" — recomendo escolher e adicionar.)

## Créditos

- **Autor / direção:** Ivo
- **Assistência de IA:** Claude Opus 4.7 (Anthropic), maio 2026
- **Inspiração:** os arcades dos anos 70, jogos de terminal em geral, e a ideia obstinada de que dá pra fazer curso decente em volta de qualquer projeto pequeno olhado de perto.

> *"Boa fuga."*
