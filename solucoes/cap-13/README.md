# Soluções — Capítulo 13: Git como narrativa de decisões

Os exercícios deste capítulo são reflexivos — não há código pra rodar. Apresento abordagem e benchmarks subjetivos.

## 13.1 Audite seu próprio histórico

Comando útil pra contar mensagens fracas:

```bash
git log --all --oneline | grep -iE '\b(fix|wip|stuff|minor|asdf|temp|update|tweak)\b' | wc -l
```

**Identifique 3 que mereciam mensagem melhor.** Tipicamente:
- Commits que envolveram decisão técnica (escolha de lib, refactor, mudança de abordagem).
- Commits grandes (>200 linhas alteradas).
- Commits que outras pessoas perguntaram depois "por que isso?".

**O que perderia em informação se contratado em 2027:**
- *Por que* foi mudado (a alternativa descartada).
- Qual problema motivou (o ticket, a reunião, o feedback).
- Trade-offs considerados.

Mensagens "fix" apagam exatamente isso.

## 13.2 Reverse engineer

Pega um commit gigante (>500 linhas alteradas). Use:

```bash
git show <hash> --stat
```

Conta arquivos mudados, agrupa por tema:
- testes
- UI
- lógica de domínio
- refactor
- config

**Cada grupo é provavelmente um commit lógico separado.**

Regra usada na hora de dividir:

> **Se você pudesse reverter um sem quebrar o outro, são commits separados.**

Exceções: refactor e mudança de feature que dependem um do outro (refactor é pré-requisito) — esses ficam emaranhados, mas dá pra ordenar (refactor primeiro, feature segundo).

## 13.3 Faça a transformação

Em um branch ainda não publicado:

```bash
git checkout -b clean-history main
git rebase -i HEAD~10
```

No editor que abrir:
- Marque commits triviais como `fixup` pra mesclar com o anterior.
- Reescreva mensagens importantes com `reword`.
- Reordene se faz sentido cronológico (decisões em ordem de aparecimento).

**Tempo típico:** 30-60 minutos pra um branch de 10 commits.

**Ganho subjetivo:** depende.
- Se o branch era seu por 2 semanas, a história provavelmente já está clara na sua cabeça — ganho pequeno *agora*, mas alto pra o você do futuro.
- Se vai compartilhar (PR pra equipe, projeto open-source), ganho enorme — diferença entre review eficiente e review caçando contexto.

**Sinal de que valeu a pena:** se ao revisar você reescreveu pelo menos uma mensagem com mais que duas frases, o exercício produziu valor.
