# Soluções — Capítulo 2: Vinte vezes por segundo

Os três exercícios são modificações do esqueleto do game loop. Apresento cada um como patch conceitual + script demonstrativo.

## 2.1 Mede tua latência — `01-medidor-latencia.sh`

Usa `EPOCHREALTIME` (bash 5+) pra medir tempo entre apertar tecla e o frame em que ela é processada.

```bash
./01-medidor-latencia.sh
```

**O que o número inclui:** drain do buffer + processamento + lógica do tick até o render. **Não inclui:** atraso entre keypress físico e byte chegar no buffer (<1 ms) e latência do display (8-16 ms em monitores típicos).

## 2.2 Tick adaptativo — `02-tick-adaptativo.sh`

Mede tempo gasto no tick e dorme só `TICK - elapsed`. Se o tick demorar mais que TICK, dorme 0 (modo overrun) — não recupera tempo perdido, mas também não acumula débito.

```bash
./02-tick-adaptativo.sh
```

## 2.3 Drain limitado — `03-drain-limitado.sh`

Limita a quantidade de teclas processadas por tick. Diferença vs descarte total:

- **Cap (essa solução):** teclas além do limite ficam no buffer e entram no próximo tick. Efeito: input *atrasado*, não *perdido*.
- **Flush total** (alternativa não implementada): chamaria `stty flush` e descartaria. Efeito: input *perdido*. Útil contra mashing/cheating; ruim em uso normal.

```bash
./03-drain-limitado.sh
```
