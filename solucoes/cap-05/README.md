# Soluções — Capítulo 5: A IA mais ingênua que existe

## 5.1 Tie-breaking aleatório

Quando `adx == ady`, sortear:

```bash
move_enemy() {
    # ... cálculo de dx, dy, adx, ady, sx, sy ...
    local nx=$ex ny=$ey
    if (( adx > ady )); then
        nx=$((ex + sx))
    elif (( ady > adx )); then
        ny=$((ey + sy))
    else
        # Empate: aleatório
        if (( RANDOM % 2 )); then
            nx=$((ex + sx))
        else
            ny=$((ey + sy))
        fi
    fi
    # ... aplicar movimento ...
}
```

**Mais fácil ou mais difícil?** Ligeiramente *mais difícil*. O determinismo da heurística "X primeiro" criava padrões previsíveis que o jogador aprendia a explorar. Aleatório quebra o padrão; o jogador precisa reagir, não só lembrar.

## 5.2 Cooldown adaptativo

```bash
get_cooldown() {
    local elapsed=$((SECONDS - start_secs))
    if (( elapsed < 20 )); then
        echo $((4 - elapsed / 10))    # 4 → 3 → 2
    else
        echo 2
    fi
}

# No loop principal:
COOLDOWN=$(get_cooldown)
if (( tick_count % COOLDOWN == 0 )); then
    move_enemy
fi
```

**Sensação:** "pressão crescente" funciona se o jogador *percebe* — adicione cue visual (cor do `o` ou do HUD aos 10 e 20 segundos). Sem feedback, ele só sente "ficou difícil" sem entender. Adicione ao menos um sinal.

## 5.3 Heurística com preview

```bash
move_enemy() {
    # ... sx, sy ...
    local nx ny
    if (( adx >= ady )); then
        nx=$((ex + sx))
        if (( nx < 0 || nx >= W )) || is_block "$nx" "$ey"; then
            # eixo dominante bloqueado, tenta secundário
            ny=$((ey + sy))
            if (( ny < 0 || ny >= H )) || is_block "$ex" "$ny"; then
                return    # ambos bloqueados, fica parado
            fi
            nx=$ex
        else
            ny=$ey
        fi
    else
        # simétrico no eixo Y (espelha o ramo acima)
        # ...
    fi
    # aplicar
}
```

**Limitação que sobra:** essa heurística melhorada ainda fica presa em becos em "U". Coloque uma ilha em forma de U virada pro inimigo e ele oscila entre as paredes. Pra resolver, você precisa de busca — capítulo 10.
