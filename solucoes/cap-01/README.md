# Soluções — Capítulo 1: O contrato com o terminal

Três exercícios; três scripts standalone neste diretório.

## 1.1 Cursor maluco — `01-cursor-maluco.sh`

Desenha `*` em posição aleatória da tela a cada tecla pressionada, até apertar `q`.

```bash
./01-cursor-maluco.sh
```

**Pontos de atenção:**
- `RANDOM % N` enviesa pra valores baixos quando `N` não divide 32768. Pra `N` pequeno (linhas/colunas de terminal), o erro é desprezível.
- Cleanup com `trap EXIT` restaura terminal mesmo se o script morrer.

## 1.2 Cleanup robusto — `02-cleanup-robusto.sh`

Cleanup que prioriza restaurar cursor antes do `stty` (caso o `stty` falhe, o cursor ainda volta).

```bash
./02-cleanup-robusto.sh
```

**Sobre `kill -9`:** SIGKILL é tratado pelo kernel sem chegar ao processo — `trap` não dispara. A defesa é evitar a situação em que SIGKILL é necessário, ou ter wrapper externo.

## 1.3 Detector de setas — `03-detector-seta.sh`

Lê uma tecla e identifica se é seta (sequência `\033[A/B/C/D`) ou caractere comum.

```bash
./03-detector-seta.sh
```

**Ambiguidade do Esc:** sem timeout no segundo `read`, o script bloqueia esperando bytes que não vão chegar quando o usuário aperta Esc puro. Com timeout 10ms, sequência completa de seta passa antes; Esc puro causa timeout e é tratado.
