# Soluções — Capítulo 6: Quando colidem

## 6.1 Detectar swap

Salve posições anteriores de ambos antes de mover; cheque depois se trocaram:

```bash
# Antes do read_input/move:
local px_old=$px py_old=$py
local ex_old=$ex ey_old=$ey

read_input
move_player
(( px == ex && py == ey )) && end_lose
# Detecção de swap após movimento do player:
if (( px == ex_old && py == ey_old && ex_old == px_old )); then
    : # swap só seria possível depois de mover o inimigo também
fi

if (( tick_count % ENEMY_COOLDOWN == 0 )); then
    move_enemy
    (( px == ex && py == ey )) && end_lose
    # Detecção de swap completa:
    if (( px == ex_old && py == ey_old && ex == px_old && ey == py_old )); then
        end_lose
    fi
fi
```

**Quão fácil é provocar manualmente:** difícil. Exige timing perfeito — o inimigo decidir ir pra `(px, py)` no exato tick que o jogador decide ir pra `(ex, ey)`. Em arena vazia com player e inimigo 4-direcionais, raríssimo.

## 6.2 Vitória parcial — sistema de pontos

```bash
score=0

# A cada tick (no loop principal):
score=$((score + 1))    # 1 ponto por tick sobrevivido

# Logo após move_enemy:
local dx=$((px - ex)) dy=$((py - ey))
local adx=${dx#-} ady=${dy#-}
if (( adx + ady == 1 )); then
    score=$((score + 50))   # adjacente sem encostar
fi
```

**Onde checar adjacência:** depois do `move_enemy`. Lição do capítulo: cheque invariantes depois de cada transição. Adjacência muda com movimento; cheque após movimento.

## 6.3 Animação de derrota (X piscando)

```bash
end_lose() {
    for ((i=0; i<3; i++)); do
        put_cell "$px" "$py" 'X'
        sleep 0.08
        put_cell "$px" "$py" ' '
        sleep 0.08
    done
    put_cell "$px" "$py" 'X'
    result="Voce foi pego em $(( SECONDS - start_secs ))s. Tente de novo!"
    sleep 0.3
    exit 0
}
```

**Duração total:** 3 × (0.08 + 0.08) + 0.3 = 0.78 segundos. **Atrapalha algum timing?** Não — `end_lose` chama `exit`, então o loop principal já parou. Os sleeps são "tempo perdido visualmente", não "tempo perdido no jogo".
