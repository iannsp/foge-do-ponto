# Apêndice C — Setup multiplataforma

> O jogo roda em quatro plataformas. Cada uma tem uma pegadinha. Esse apêndice te poupa horas.

## Linux

A plataforma de desenvolvimento original. Praticamente nada a configurar.

```bash
git clone <repo>
cd foge-do-ponto
chmod +x foge-do-ponto.sh
./foge-do-ponto.sh
```

### Versão de bash

Distribuições Linux modernas (Ubuntu 22.04+, Fedora 36+, Debian 12+, Arch) vêm com bash 5+. Pra checar:

```bash
echo "$BASH_VERSION"
```

Se você está num bash 4 (raro hoje em Linux), `EPOCHREALTIME` não existe — veja "Fallbacks" abaixo.

### Terminal

Terminal padrão do GNOME, KDE, Konsole, alacritty, kitty, xterm — todos suportam ANSI básico. Não há configuração necessária.

### Permissões

Não exige `sudo`. Se você clonou em diretório seu, tudo funciona.

## macOS

Pegadinha principal: macOS vem com **bash 3.2** por padrão, por motivos de licença (versões posteriores usam GPLv3, e a Apple parou de atualizar). Bash 3.2 não tem `EPOCHREALTIME`, não tem arrays associativos modernos, e tem comportamento diferente em alguns edge cases.

### Solução: instalar bash via Homebrew

```bash
brew install bash
```

Isso instala em `/opt/homebrew/bin/bash` (Apple Silicon) ou `/usr/local/bin/bash` (Intel). Pra usar:

```bash
/opt/homebrew/bin/bash foge-do-ponto.sh
```

Ou edite o shebang do script:

```bash
#!/usr/bin/env bash    # vai usar o primeiro `bash` no PATH
```

Se você adicionou o Homebrew ao PATH, isso vai pegar a versão nova. Pra forçar:

```bash
#!/opt/homebrew/bin/bash
```

(Menos portável, mais explícito.)

### Pegadinhas adicionais

- **`mktemp` é diferente.** O macOS tem BSD `mktemp` em vez de GNU. A sintaxe `mktemp -u "$prefix.XXXXXX"` funciona nas duas, mas `-d` (criar diretório) tem comportamento ligeiramente diferente. O livro só usa `-u`, então não há problema.
- **`stty` é compatível.** Stty BSD vs GNU diferem em flags raras, mas `-icanon`, `min`, `time`, `-echo` funcionam idênticos.
- **`date` é diferente.** GNU `date -d "1 day ago"` não existe em BSD. O livro usa só `$SECONDS` e `EPOCHREALTIME`, então não importa.
- **Terminal.app.** Funciona, mas não é o mais rápido. iTerm2 ou Alacritty rendem melhor pra jogos com tick rápido.

### Versão sem Homebrew

Se você não pode instalar nada, o jogo ainda *funciona* em bash 3.2, mas com limitações:

- Sem `EPOCHREALTIME` — substitua por `date +%s` (forka, mais lento, precisão de segundo).
- Profiling do capítulo 7 fica menos preciso.
- Algumas otimizações exigem reescrita.

Não recomendo. Instala bash 5 e pronto.

## Windows (via WSL)

A solução oficial pra rodar bash em Windows é o WSL — *Windows Subsystem for Linux*. Em essência: Linux completo dentro do Windows, terminal nativo.

### Setup

Como administrador no PowerShell:

```powershell
wsl --install
```

Reboot. Isso instala Ubuntu por padrão. Depois:

```bash
sudo apt update
sudo apt install bash git
git clone <repo>
cd foge-do-ponto
bash foge-do-ponto.sh
```

### Terminal

Windows Terminal é o melhor pra usar com WSL. Suporta ANSI moderno, cores 256, font customizável.

PowerShell 7+ e cmd.exe **não** rodam o jogo — são shells diferentes, com semântica diferente. Use bash via WSL.

### Pegadinha: line endings

Se você editou o arquivo no Windows (em editor que salva CRLF), o script pode falhar com erros estranhos. Converta:

```bash
sed -i 's/\r$//' foge-do-ponto.sh
```

Ou use editor com config "LF" pra Unix files (VS Code, Sublime, etc. detectam por extensão `.sh`).

### Performance

WSL2 (padrão atual) tem performance equivalente a Linux nativo pra processos contidos. O jogo roda igualmente bem.

## Termux (Android)

Termux é um emulador de terminal pra Android com pacotes Linux-like. Surpreendentemente, o jogo roda bem em celular.

### Setup

Instale Termux do F-Droid (versão da Play Store está desatualizada).

```bash
pkg update
pkg install bash git
git clone <repo>
cd foge-do-ponto
bash foge-do-ponto.sh
```

### Pegadinhas

- **Teclado.** Termux tem soft keyboard. WASD em soft keyboard é tortuoso. Funciona melhor com teclado físico Bluetooth.
- **Tamanho de tela.** Telinha de celular comporta a arena 40×20 só em landscape com fonte pequena. Pode reduzir W e H se quiser jogar em portrait.
- **Bash version.** Vem bash 5+, sem problemas.
- **Sem `tput cup`?** Termux pode não ter `tput` por padrão. Como o livro substituiu `tput` por ANSI inline no capítulo 7, você não precisa dele.

## Versões de bash e fallbacks

### Detecção

```bash
if [[ "${BASH_VERSINFO[0]}" -lt 5 ]]; then
    echo "Bash 5+ recomendado. Você está em $BASH_VERSION." >&2
fi
```

### Fallback pra `EPOCHREALTIME` (bash 4)

```bash
if [[ -n "${EPOCHREALTIME:-}" ]]; then
    now_us() { printf '%s' "${EPOCHREALTIME/.}"; }
else
    # Fallback usando date — forka, mas é o que dá
    now_us() { date +%s%6N; }    # GNU date
    # ou em macOS sem GNU coreutils:
    # now_us() { python3 -c 'import time; print(int(time.time()*1000000))'; }
fi
```

`EPOCHREALTIME` retorna `1234567890.123456` (segundos.microssegundos). `${EPOCHREALTIME/.}` remove o ponto, dando microssegundos como inteiro.

### Fallback pra arrays associativos (bash 3)

Não há fallback prático. Bash 3 não tem `declare -A`. Reescreva pra usar arrays indexados ou strings com delimitador.

Pra o jogo deste livro: como já uso arrays indexados em quase tudo, o impacto é pequeno.

## Coreutils: GNU vs BSD

Linux usa GNU coreutils. macOS e BSDs usam BSD. Diferenças que aparecem no projeto:

| Comando | GNU              | BSD                | Equivalente portátil       |
|---------|------------------|--------------------|----------------------------|
| `mktemp -u`  | `XXXXXX` | `XXXXXX`           | Funciona nos dois.         |
| `sed -i`     | `-i`     | `-i ''`            | Use uma versão temp.       |
| `date -d`    | sim      | não                | Use `python` ou aceite só `+%s`. |
| `find -mtime`| sim      | sim mas sem `-printf` | Reduza features.        |

O jogo deste livro é minúsculo e não usa nenhum desses casos críticos. Mas se você for estender (replay system, scoreboard com timestamps formatados, etc.), provavelmente vai bater nelas.

## Como verificar se tudo funciona

Rotina de smoke test:

```bash
# 1. Versão
bash --version

# 2. Recursos importantes
echo "EPOCHREALTIME: ${EPOCHREALTIME:-NAO}"
echo "Bash version major: ${BASH_VERSINFO[0]}"
declare -A test_assoc 2>&1 | head -1   # deve ser silencioso

# 3. Comandos externos
for cmd in stty mkfifo printf read; do
    command -v "$cmd" >/dev/null && echo "OK $cmd" || echo "FALTA $cmd"
done

# 4. Terminal
echo "TERM=$TERM"
[ -t 0 ] && echo "stdin é tty" || echo "stdin NAO é tty"
[ -t 1 ] && echo "stdout é tty" || echo "stdout NAO é tty"

# 5. ANSI
printf '\033[31mvermelho?\033[0m\n'
printf '\033[1;33mamarelo negrito?\033[0m\n'
```

Se todos passarem, o jogo deve rodar.

## Distribuir o jogo

O melhor formato pra distribuição é **um arquivo só**:

```bash
chmod +x foge-do-ponto.sh
```

Pra empacotar pra outras plataformas:

- **Linux:** package via `.deb`, `.rpm`, `.pkg.tar.zst`, `flatpak`, `snap`. Overkill pra script de bash.
- **macOS:** `brew tap` próprio, ou só "baixe e dê chmod".
- **Windows:** zipar com README explicando WSL. Não vai virar `.exe`.
- **Termux:** F-Droid distribui scripts via Termux scripts; provavelmente "git clone" é o mais simples.

Pra hobby, "git clone + bash arquivo.sh" é suficiente em todas as plataformas.

## Se algo não funciona

A ordem de verificação:

1. **Bash version** — bash 5+ recomendado, bash 4 com fallback, bash 3 não vai longe.
2. **TERM variable** — deve ser xterm-256color, alacritty, ou similar moderno.
3. **Line endings** — converta CRLF pra LF se editou em Windows.
4. **Permissões** — `chmod +x foge-do-ponto.sh`.
5. **PATH** — `command -v bash` deve apontar pra bash certo.
6. **Cleanup pendente** — se um run anterior crashou em modo raw, abra novo terminal ou rode `stty sane` pra reset.

Se ainda não funciona, abra issue no repo com:
- Saída do smoke test acima
- `uname -a`
- `bash --version`
- O que você fez, o que esperava, o que aconteceu
