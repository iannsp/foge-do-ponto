# Soluções — Capítulo 10: BFS e pathfinding

## 10.1 A* com heurística Manhattan

Substitua a fila simples do BFS por *priority queue* ordenada por `f = g + h`, onde:
- `g[v]` = distância acumulada da origem até `v`
- `h(v)` = estimativa até o destino. Manhattan: `|dx| + |dy|`.

Em bash, sem PQ nativo, simule com array ordenado por inserção (lento) ou aceite re-ordenação a cada pop. Pseudocódigo:

```
queue = [(h(source), source)]   # (f, node)
g = {source: 0}
while queue não vazio:
    pop nó com menor f
    se é destino: reconstrói caminho, retorna
    pra cada vizinho v:
        novo_g = g[atual] + 1
        se v não visitado ou novo_g < g[v]:
            g[v] = novo_g
            f = novo_g + h(v)
            push (f, v)
            parent[v] = atual
```

**Comparação típica em arena 40×20 livre:** BFS visita ~800 nós (todos); A* visita ~50-100. **Em arena com muitas ilhas:** diferença diminui — Manhattan superestima distância através de obstáculos, fazendo A* explorar mais nós que o necessário.

## 10.2 Pathfinding com pesos — Dijkstra

Quando algumas células custam mais (pântano custa 2, terreno normal 1), BFS não serve — assume custo uniforme. Substitua por Dijkstra:

```
queue = priority queue ordenada por dist
dist = {source: 0}
push (0, source)
while queue não vazio:
    pop (d, u) com menor d
    se d > dist[u]: skip   # visitado já com caminho mais curto
    se u é destino: retorna
    pra cada vizinho v:
        novo = dist[u] + weight(u, v)
        se novo < dist[v]:
            dist[v] = novo
            parent[v] = u
            push (novo, v)
```

**Estrutura mais difícil:** priority queue. Em bash sem nativo, opções:
- Array sort em cada pop (`O(n log n)` por pop → `O(V² log V)` total). Aceitável pra arena pequena.
- Heap manual em array indexado (mais rápido, mais código).

## 10.3 BFS bidirecional

Dois BFSes simultâneos: um partindo da origem (`fwd`), outro do destino (`bwd`). Cada um tem fila e visitados próprios. A cada iteração, expanda um nó de cada. Pare quando *um BFS visitar um nó já visitado pelo outro* — esse nó é o ponto de encontro.

```
fwd_queue = [source]; fwd_visited[source] = 1
bwd_queue = [target]; bwd_visited[target] = 1
fwd_parent = {}; bwd_parent = {}
meeting = -1

while ambas filas não vazias:
    # Expand 1 nó de fwd
    u = pop fwd_queue
    pra cada vizinho v:
        se bwd_visited[v]:
            meeting = v; break out  # encontraram
        se não fwd_visited[v]:
            fwd_visited[v] = 1
            fwd_parent[v] = u
            push fwd_queue, v

    # Expand 1 nó de bwd (simétrico)
    ...
```

**Caminho final:** caminhe `meeting` → `source` via `fwd_parent`, e `meeting` → `target` via `bwd_parent`. Concatena reverso da primeira metade com a segunda.

**Pior caso:** N nós (igual BFS unidirecional). **Caso médio:** drasticamente menor — em grade aberta, dois "círculos" de busca pequenos cobrem menos área que um grande.

**Detalhe complexo:** condição de parada precisa verificar se o nó *ainda não-expandido* já é alcançável do outro lado. Diferentes implementações tratam diferente; o esboço acima checa a cada vizinho gerado, simples mas funciona.
