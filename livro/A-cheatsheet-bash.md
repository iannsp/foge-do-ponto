# Apêndice A — Cheatsheet bash usado no livro

> Referência compacta. Não é tutorial; é dicionário.

Este apêndice cobre apenas o que aparece no livro. Pra documentação completa, `man bash` (ou <https://www.gnu.org/software/bash/manual/>).

## Configuração de script

```bash
#!/usr/bin/env bash    # shebang: roda com bash do PATH
set -u                 # erro se variável não declarada for usada
set -e                 # sai no primeiro erro (não usado no jogo, mas comum)
set -o pipefail        # um pipeline falha se qualquer comando falhar
```

## Variáveis

```bash
NAME="valor"           # atribuição (sem espaços ao redor de =)
echo "$NAME"           # expansão simples (com aspas, sempre)
echo "${NAME}"          # forma "blindada" — útil quando colado em outra string
```

### Expansões úteis

```bash
${VAR:-default}        # valor de VAR, ou "default" se vazio/unset
${VAR:=default}        # se VAR vazio/unset, atribui "default" e retorna
${VAR:+x}              # "x" se VAR não-vazio, "" caso contrário
${VAR+x}               # "x" se VAR setado (mesmo vazio), "" se unset
${VAR#prefixo}         # remove o menor prefixo que casa
${VAR##prefixo}        # remove o maior prefixo que casa
${VAR%sufixo}          # remove o menor sufixo que casa
${VAR%%sufixo}         # remove o maior sufixo que casa
${VAR/old/new}         # substitui primeira ocorrência
${VAR//old/new}        # substitui todas as ocorrências
${#VAR}                # comprimento da string
${VAR:offset:length}   # substring
```

**Truque do livro:** `${VAR#-}` produz valor absoluto pra inteiros — remove o `-` se houver, retorna inalterado se não.

## Variáveis especiais usadas

```bash
$RANDOM                # inteiro pseudo-aleatório 0-32767
$SECONDS               # segundos desde início do shell
$EPOCHREALTIME         # segundos.microssegundos atual (bash 5+)
$BASH_VERSION          # versão do bash
$$                     # PID do shell atual
$!                     # PID do último comando em background
$#                     # número de argumentos passados à função
$@                     # todos os argumentos
$1, $2, ...            # argumentos posicionais
$?                     # exit code do último comando
```

## Arrays indexados

```bash
declare -a ARR=()              # cria array vazio
ARR=(a b c)                    # inicialização literal
ARR[5]=valor                   # set por índice (esparso ok)
ARR+=(novo)                    # append
echo "${ARR[3]}"               # leitura
echo "${ARR[@]}"               # todos os elementos
echo "${#ARR[@]}"              # quantidade de elementos
echo "${!ARR[@]}"              # índices que existem
unset 'ARR[5]'                 # remove elemento
```

**Truque do livro:** `${ARR[$i]+x}` testa se a posição `$i` foi setada, sem distinguir valor "" de unset.

## Arrays associativos

```bash
declare -A MAP=()
MAP["chave"]="valor"
echo "${MAP["chave"]}"
echo "${!MAP[@]}"              # todas as chaves
```

**Atenção:** mais lento que arrays indexados. No BFS do capítulo 10, faz diferença.

## Aritmética

Use `(( ... ))` pra expressões aritméticas:

```bash
(( a > b ))                    # condição (sucesso se verdadeiro)
(( count++ ))                  # incremento
(( total = a + b * 2 ))        # atribuição
result=$(( a + b * 2 ))        # captura num var
```

Operadores: `+ - * / %`, `== != < > <= >=`, `&& || !`, `& | ^ ~ << >>`.

**Importante:** `(( ))` retorna falha se expressão for `0`. Por isso `(( count++ ))` falha quando count era 0 (incrementa antes de testar). Use `(( ++count ))` se a ordem importa, ou `((count++)) || true`.

## Comparações de string e teste

Use `[[ ... ]]` pra strings e arquivos (não `[ ]` — `[[ ` é mais seguro):

```bash
[[ "$VAR" == "x" ]]            # igualdade
[[ "$VAR" != "x" ]]            # diferente
[[ -z "$VAR" ]]                # vazio
[[ -n "$VAR" ]]                # não-vazio
[[ "$VAR" =~ ^[0-9]+$ ]]       # regex
[[ -e arquivo ]]               # existe
[[ -f arquivo ]]               # é arquivo regular
[[ -d dir ]]                   # é diretório
[[ -x arquivo ]]               # é executável
```

## Estruturas de controle

```bash
if cmd; then ...; elif ...; then ...; else ...; fi

while cmd; do ...; done
until cmd; do ...; done

for i in 1 2 3; do ...; done
for ((i=0; i<10; i++)); do ...; done

case "$VAR" in
    a) cmd ;;
    b|c) cmd ;;
    *) default ;;
esac

cmd1 && cmd2                   # roda cmd2 se cmd1 sucesso
cmd1 || cmd2                   # roda cmd2 se cmd1 falha
```

`break N` sai de N loops aninhados. `continue N` pula pra próxima iteração N níveis acima. Útil em validação aninhada.

## Funções

```bash
my_function() {                # forma POSIX
    local x="$1"               # parâmetro local
    local -a ARR=()            # array local
    echo "$x"                  # stdout
    return 0                   # exit code (0 = sucesso)
}

my_function "argumento"
result=$(my_function "x")      # captura stdout
```

**Sem return de valor.** Funções retornam exit code (0-255). Pra "retornar dado", use stdout (`echo`) e capture com `$(...)`, ou setar variável global. Subshells de `$(...)` forkam — se você está num hot loop, prefira variável global.

## Redirecionamento

```bash
cmd > arquivo                  # stdout pra arquivo
cmd >> arquivo                 # stdout, append
cmd 2> arquivo                 # stderr pra arquivo
cmd &> arquivo                 # stdout + stderr
cmd 2>&1                       # stderr pra stdout
cmd > /dev/null 2>&1           # silencia tudo
cmd < arquivo                  # stdin de arquivo
cmd << EOF
texto
EOF                            # heredoc
```

## File descriptors

```bash
exec 3> arquivo                # abre fd 3 pra escrita
exec 3< arquivo                # abre fd 3 pra leitura
exec 3<> arquivo               # abre fd 3 pra leitura E escrita
echo "x" >&3                   # escreve no fd 3
read line <&3                  # lê do fd 3
exec 3>&-                      # fecha fd 3
```

**Truque do livro (cap. 7):** `exec 7<> /tmp/fifo` abre FIFO em modo dual sem bloquear, viabilizando `read -t TIMEOUT -u 7` como sleep sem fork.

## Trap

```bash
trap 'cmd' SIGNAL [SIGNAL ...]
```

Sinais comuns:
- `EXIT` — saída do script (qualquer motivo)
- `INT` — Ctrl+C
- `TERM` — kill padrão
- `ERR` — erro não-tratado
- `HUP` — terminal fechado

```bash
cleanup() { echo "saindo"; }
trap cleanup EXIT INT TERM     # cleanup roda em qualquer das saídas
```

## Builtins importantes

### `read`

```bash
read VAR                       # lê uma linha
read -r VAR                    # sem interpretar backslash
read -s VAR                    # silencia eco
read -n N VAR                  # lê N caracteres
read -t T VAR                  # timeout T segundos
read -u FD VAR                 # lê do fd N
read -p "prompt" VAR           # mostra prompt
read -rsn1 -t 0.001 k          # combo do livro: raw, silente, 1 char, 1ms timeout
```

### `printf`

```bash
printf "format" args...
%s   string
%d   inteiro
%f   float
%x   hexa
%b   interpreta backslash escapes
%%   literal %
```

**`printf` é builtin** — preferível a `echo` em hot loop. Sem fork.

### `local`

Dentro de função, declara variável local:

```bash
my_function() {
    local x="$1"
    local -a arr=(a b c)
    local -i n=10              # inteiro
}
```

Sem `local`, atribuir em função afeta variável global. Bug fácil de cometer.

### `command`, `type`

```bash
command -v ferramenta          # caminho do executável (vazio se não existe)
type ferramenta                # mais detalhe sobre o que é
```

Útil pra checar se uma ferramenta está disponível antes de usar.

## Padrões de bash usados no livro

### Validação de comando externo

```bash
need_cmd() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "Falta: $1" >&2
        exit 1
    fi
}
need_cmd stty
need_cmd tput
```

### Estado salvo/restaurado em trap

```bash
STATE_BACKUP=$(get_state)
trap 'restore_state "$STATE_BACKUP"' EXIT
modify_state
```

### Loop de drain de input

```bash
local k
while read -rsn1 -t 0.001 k; do
    process_key "$k"
done
```

### Sleep sem fork

```bash
mkfifo "$FIFO"
exec 7<> "$FIFO"
rm "$FIFO"
read -t "$DELAY" -u 7 _ 2>/dev/null || true
```

### Valor absoluto de inteiro

```bash
abs_val=${num#-}               # remove '-' se houver
```

### Sign function (sx = sign(dx))

```bash
sx=0
(( dx > 0 )) && sx=1
(( dx < 0 )) && sx=-1
```

### Modulo aritmético em loop de tick

```bash
if (( tick_count % N == 0 )); then
    do_thing_every_N_ticks
fi
tick_count=$((tick_count + 1))
```

## Pegadinhas comuns

1. **Espaços importam em atribuição.** `x=1` é atribuição; `x = 1` é "rodar comando x com argumentos = e 1".
2. **Aspas em variável.** Sem aspas, palavras são divididas por espaço. Sempre `"$VAR"`, exceto em `(( ))` e `[[ ]]` (que são contextos especiais).
3. **`[ ]` vs `[[ ]]`.** O segundo é mais seguro (não divide palavras, suporta `==` e regex). Use `[[ ]]`.
4. **`$( )` forka.** Em hot loop, evita. Prefira variáveis globais ou `printf -v`.
5. **`for x in $(cmd)`** divide saída por espaço — quebra com nomes contendo espaços. Use `while read` line-a-linha.
6. **`function name() {}` vs `name() {}`.** Os dois funcionam, mas `function` é específico de bash. POSIX só aceita o segundo. Por consistência, use sem `function`.

## Versão de bash

Pra checar:

```bash
echo "$BASH_VERSION"           # ex: 5.2.21(1)-release
```

Recursos do livro por versão:
- `EPOCHREALTIME` — bash 5.0+
- `${VAR@operator}` (transformations) — bash 5.0+
- Arrays associativos (`declare -A`) — bash 4.0+
- `[[ =~ regex ]]` — bash 3.0+

## Recursos pra aprofundar

- `man bash` — referência completa, denso mas correto
- *The Bash Hackers Wiki* — <https://wiki.bash-hackers.org/> — explicações didáticas
- `shellcheck` — linter que pega 80% dos bugs antes de você cometer
- *Pro Bash Programming* (Chris F. A. Johnson) — livro denso pra quem quer aprofundar
