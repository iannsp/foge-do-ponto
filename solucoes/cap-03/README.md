# Soluções — Capítulo 3: O primeiro frame

Os exercícios deste capítulo modificam o estado do código pós-cap-03 (arena desenhada, jogador parado). Como o repositório usa tags compactas, o snapshot mais próximo é `cap-06` (jogo básico completo) — você precisa mentalmente "rebobinar" pra antes do movimento WASD entrar.

## 3.1 Marca d'água

Função separada, chamada após `draw_arena`:

```bash
draw_watermark() {
    put_cell $((W-2)) $((H-2)) 'O'
}

# Setup:
draw_arena
draw_watermark
put_cell "$px" "$py" '#'
```

**Por que função separada e não dentro de `draw_arena`:** desacopla "borda" (estrutural) de "marca d'água" (decorativa). Se um dia você quiser arena sem marca, basta não chamar.

## 3.2 Pisca-pisca

```bash
tick_count=0
while true; do
    if (( tick_count % 2 == 0 )); then
        put_cell "$px" "$py" '#'
    else
        put_cell "$px" "$py" ' '
    fi
    tick_count=$((tick_count + 1))
    sleep "$TICK"
done
```

**Por que é péssima ideia em jogo de ação:** com tick 0.1s, pisca a 5 Hz — o jogador some 50% do tempo. **Quando faz sentido:** indicadores temporários (jogador invencível pisca por 2 segundos), feedback de aviso (HUD pisca quando vida baixa). Estado *transiente*, não permanente.

## 3.3 HUD parcial

Separe layout estático (uma vez) de campo dinâmico (a cada update):

```bash
draw_hud_static() {
    printf '\033[%d;1HTempo: --s  |  WASD: mover  |  Q: sair' $((H+2))
}

update_hud_time() {
    # Posiciona exatamente nos 2 caracteres que mudam
    printf '\033[%d;8H%2d' $((H+2)) "$remaining"
}
```

**O princípio:** render incremental escala fractal. Mesmo dentro de uma linha de HUD, atualize só a célula que mudou.
