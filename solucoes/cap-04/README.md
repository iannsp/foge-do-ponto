# Soluções — Capítulo 4: Quem controla quem

## 4.1 Setas também

Substitua `read_input` por uma versão que detecta tanto WASD quanto setas:

```bash
read_input() {
    local k k2 k3
    last_dir=""
    while read -rsn1 -t 0.001 k; do
        if [[ "$k" == $'\033' ]]; then
            read -rsn1 -t 0.005 k2 || continue
            [[ "$k2" != "[" ]] && continue
            read -rsn1 -t 0.005 k3 || continue
            case "$k3" in
                A) last_dir=U ;;
                B) last_dir=D ;;
                C) last_dir=R ;;
                D) last_dir=L ;;
            esac
        else
            case "$k" in
                w|W) last_dir=U ;;
                s|S) last_dir=D ;;
                a|A) last_dir=L ;;
                d|D) last_dir=R ;;
                q|Q) exit 0 ;;
            esac
        fi
    done
}
```

**Ambiguidade do Esc puro:** `read` de `k2` dá timeout — `continue` ignora. Você não tem como distinguir Esc puro de Esc com lag de teclado. Em jogo, ignorar é OK; se quiser usar Esc como pausa, aceite ambiguidade ou aumente timeout.

## 4.2 Modifier de velocidade

```bash
case "$k" in
    w) last_dir=U; speed=1 ;;
    W) last_dir=U; speed=2 ;;
    # ...
esac

move_player() {
    for ((i=0; i<speed; i++)); do
        # lógica original aqui (movimento + colisão de borda)
    done
}
```

**Quebra a invariante** "uma célula por tick" — vira "*até* `speed` células por tick". Reformule. Custo: detecção de colisão precisa rodar entre cada célula intermediária, senão o jogador "atravessa" o inimigo.

## 4.3 Wrap toroidal

```bash
move_player() {
    local nx=$px ny=$py
    case "$last_dir" in
        U) ny=$((py-1)) ;;
        D) ny=$((py+1)) ;;
        L) nx=$((px-1)) ;;
        R) nx=$((px+1)) ;;
        *) return ;;
    esac
    nx=$(( (nx + W) % W ))    # wrap horizontal
    ny=$(( (ny + H) % H ))    # wrap vertical
    put_cell "$px" "$py" ' '
    px=$nx; py=$ny
    put_cell "$px" "$py" '#'
}
```

**Mudança de gênero:** sem cantos, "encurralar" desaparece. O jogo vira mais Pac-Man, menos Asteroids. A IA do inimigo precisaria considerar caminho mais curto pelo wrap (BFS num torus), o que muda a topologia do grafo.
