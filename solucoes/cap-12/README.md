# Soluções — Capítulo 12: Decisões de design como conteúdo

## 12.1 Inverter o dial

Implemente, jogue 5 partidas com cada config, registre o tempo até a derrota:

```
Ilhas 2x2: 60s, 60s, 47s, 60s, 60s    (média ~57.4s)
Ilhas 6x4+: 23s, 41s, 18s, 36s, 28s   (média ~29.2s)
```

(Números fictícios.) **Estatisticamente significativo:** muito. **Subjetivamente:** o jogo *sente* completamente diferente. O de 2×2 é "espera 60 segundos andando". O de 6×4+ é "decisão a cada 5 segundos". Os dois sentidos batem.

## 12.2 Tier de dificuldade

```bash
EASY()    { TICK=0.04;  ENEMY_COOLDOWN=5; N_ISLANDS_MAX=3; DURATION=45; }
NORMAL()  { TICK=0.03;  ENEMY_COOLDOWN=4; N_ISLANDS_MAX=4; DURATION=60; }
HARD()    { TICK=0.025; ENEMY_COOLDOWN=3; N_ISLANDS_MAX=5; DURATION=90; }
```

**Constantes que mudam em todos os tiers:** TICK, COOLDOWN, ISLANDS, DURATION. **Constantes fixas:** W, H (a arena é a mesma — mudar tamanho da arena vira "outro jogo").

**Insight:** dificuldade não é "uma constante mais agressiva" — é uma combinação coesa que muda o feel. EASY tem tick mais lento (forgiving), inimigo mais lento, menos ilhas; HARD tem o oposto. Mexer um sem o outro (só TICK rápido com inimigo lento, por exemplo) produz feel "estranho" — não é nem fácil nem difícil, é desbalanceado.

## 12.3 `balance.conf` externo

Um arquivo separado:

```bash
# balance.conf
W=40
H=20
TICK=0.03
ENEMY_COOLDOWN=4
DURATION=60
N_ISLANDS_MIN=3
N_ISLANDS_MAX=4
```

E no `foge-do-ponto.sh`:

```bash
# Carrega config se existe; senão usa defaults
[[ -f balance.conf ]] && source balance.conf
: ${TICK:=0.03}
: ${ENEMY_COOLDOWN:=4}
# ... etc ...
```

**Vantagens:**
- Trocar config sem editar script.
- Múltiplos presets via `source easy.conf` vs `source hard.conf`.
- Modders ajustam sem mexer em código fonte.

**Desvantagens:**
- Dependência adicional (arquivo precisa existir).
- Pessoa pode `rm balance.conf` por engano.
- Distribuir o jogo vira "dois arquivos" em vez de um.

**Quando vence cada solução:**
- *Hardcoded:* hobby pequeno, distribuição simples.
- *Externalizado:* projeto que espera múltiplos perfis ativos, ou que distribui pra usuários que vão fritar com configurações.
