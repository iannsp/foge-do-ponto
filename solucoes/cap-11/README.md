# Soluções — Capítulo 11: Latência percebida vs real

## 11.1 Anti-frustration

Mensagem específica baseada em quanto tempo o jogador sobreviveu antes de perder:

```bash
end_lose() {
    local elapsed=$((SECONDS - start_secs))
    if (( elapsed < 5 )); then
        result="Comecou apertado! Tente outra vez."
    elif (( elapsed < 30 )); then
        result="Voce foi pego em ${elapsed}s."
    else
        result="Quase la! Sobreviveu ${elapsed}s."
    fi
    # ... animação X piscando, exit ...
}
```

**Outros casos especiais que valem mensagens próprias:**
- Vitória apertada (último segundo): "Por um triz!"
- Vitória sem aproximação do `o` (passou longe sempre): "Voce nem suou."
- Múltiplas mortes consecutivas (precisa contador persistente): "Tenta de novo, tu vai conseguir."

## 11.2 Trail do inimigo

```bash
declare -a TRAIL_X TRAIL_Y TRAIL_AGE

move_enemy() {
    bfs_next_step "$ex" "$ey" "$px" "$py"
    (( bfs_dx == 0 && bfs_dy == 0 )) && return

    # Registra posição atual no trail
    TRAIL_X+=("$ex"); TRAIL_Y+=("$ey"); TRAIL_AGE+=(0)

    # Move
    put_cell "$ex" "$ey" ' '
    ex=$((ex + bfs_dx)); ey=$((ey + bfs_dy))
    put_cell "$ex" "$ey" 'o'

    # Envelhece e renderiza trail
    local i
    for i in "${!TRAIL_AGE[@]}"; do
        TRAIL_AGE[$i]=$((TRAIL_AGE[$i] + 1))
        if (( TRAIL_AGE[$i] >= 2 )); then
            put_cell "${TRAIL_X[$i]}" "${TRAIL_Y[$i]}" ' '
            unset 'TRAIL_X[$i]' 'TRAIL_Y[$i]' 'TRAIL_AGE[$i]'
        else
            put_cell "${TRAIL_X[$i]}" "${TRAIL_Y[$i]}" '.'
        fi
    done
}
```

**Ajuda ou confunde:** ajuda — visualiza onde o `o` esteve, permitindo leitura antecipada do path. Pode tornar o jogo *mais fácil* (informação extra). Ajuste o número de ticks que cada rastro persiste pra balancear.

## 11.3 Pulso de tempo

```bash
last_beep_sec=$start_secs
# A cada tick:
current_sec=$((SECONDS - start_secs))
if (( current_sec > last_beep_sec )); then
    printf '\a'
    last_beep_sec=$current_sec
fi
```

**Legal por 5s, enlouquecedor por 60:** confirmado. Beep regular vira ruído branco — o cérebro deixa de dar atenção, e quando precisa virar urgente (último 5 segundos) já não chama. Reformule:
- Beep só nos últimos 10 segundos (pressão crescente).
- Ou beep em marcos importantes (metade do tempo, 10s restantes, 0).
- Ou aumentar frequência conforme se aproxima do fim (1 beep/seg → 2/seg → 4/seg).
