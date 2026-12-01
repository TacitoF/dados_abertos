# Fato única com chaves substitutas — Plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Substituir `fct_voos_mensal` e `fct_carga_mensal` por uma única `fct_transporte_mensal` que referencia as dimensões só por chaves substitutas.

**Architecture:** `dim_tempo` ganha `sk_tempo` (inteiro AAAAMMDD) e `dim_aeroporto` ganha `sk_aeroporto` (hash). Duas macros novas geram essas chaves do mesmo jeito na dimensão e na fato. A fato nova é incremental `delete+insert` filtrando por `sk_tempo`.

**Tech Stack:** dbt-core 1.12.7 + dbt-postgres 1.11.0 (`~/dbt-venv/bin/dbt`), dbt_utils, Postgres `analytics`, schema `dbt_anac`.

**Spec:** `docs/superpowers/specs/2026-12-01-fato-unica-chaves-substitutas-design.md`

## Global Constraints

- Usar sempre `~/dbt-venv/bin/dbt` (o `dbt` do PATH é 2.0 e não suporta Postgres). Abreviado abaixo como `DBT`.
- `sk_tempo`: inteiro no formato `AAAAMMDD` (ex.: `20260101`).
- `sk_aeroporto`: `dbt_utils.generate_surrogate_key` sobre `sigla` só.
- Fato: `unique_key` = `sk_empresa, sk_tempo, sk_aeroporto_origem, sk_aeroporto_destino, natureza, grupo_de_voo`.
- Grão diário de `dim_tempo` (mudança não commitada do usuário) é mantido.
- Não dropar tabelas no banco; apenas documentar o comando.

## Review Focus

- Segunda execução incremental (sem `--full-refresh`) não pode duplicar linhas — Task 2, Step 6.
- Aeroporto com sigla nula: a chave na fato tem de casar com a da dimensão (o hash do dbt_utils trata nulo igual nos dois lados) — coberto pelos testes `relationships` da Task 2.
- `sk_tempo` da fato (1º dia do mês) tem de existir em `dim_tempo` com grão diário — `relationships` da Task 2.
- Somas das 9 medidas iguais às das fatos antigas — Task 2, Step 5.
- Grão único na fato — `dbt_utils.unique_combination_of_columns` da Task 2.

---

### Task 1: Chaves substitutas nas dimensões

**Files:**
- Create: `macros/chave_tempo.sql`, `macros/chave_aeroporto.sql`
- Modify: `macros/gerar_dim_tempo.sql`, `models/marts/dim_aeroporto.sql`, `models/marts/schema.yml` (blocos `dim_tempo`, `dim_aeroporto`)
- Inclui no commit: `models/marts/dim_tempo.sql` (mudança `'day'` já existente)

**Interfaces:**
- Produces:
  - `{{ chave_tempo(expr_data) }}` → expressão SQL `int` no formato AAAAMMDD a partir de uma expressão `date` (ex.: `to_char(expr, 'YYYYMMDD')::int`).
  - `{{ chave_aeroporto(coluna) }}` → `dbt_utils.generate_surrogate_key([coluna])`.
  - `dim_tempo.sk_tempo` (int, primeira coluna), `dim_aeroporto.sk_aeroporto` (primeira coluna).

- [ ] **Step 1: Escrever os testes** em `schema.yml`: `sk_tempo` com `not_null` + `unique` em `dim_tempo`; `sk_aeroporto` com `not_null` + `unique` em `dim_aeroporto`.
- [ ] **Step 2: Rodar e ver falhar** — `DBT test --select dim_tempo dim_aeroporto` → FAIL/erro de coluna `sk_tempo`/`sk_aeroporto` inexistente.
- [ ] **Step 3: Implementar** as duas macros e usar em `gerar_dim_tempo` (`{{ chave_tempo('date_' ~ granularidade) }} as sk_tempo`) e em `dim_aeroporto` (`{{ chave_aeroporto('sigla') }} as sk_aeroporto` no select final).
- [ ] **Step 4: Rodar e ver passar** — `DBT build --select dim_tempo dim_aeroporto` → todos PASS. Conferir: `DBT show --inline "select sk_tempo, data from {{ ref('dim_tempo') }} where data = '2026-01-01'"` → `20260101`.
- [ ] **Step 5: Commit**
  ```bash
  git add macros/chave_tempo.sql macros/chave_aeroporto.sql macros/gerar_dim_tempo.sql models/marts/dim_tempo.sql models/marts/dim_aeroporto.sql models/marts/schema.yml
  git commit -m "feat(dbt): adiciona chaves substitutas em dim_tempo e dim_aeroporto"
  ```

### Task 2: Fato única `fct_transporte_mensal`

**Files:**
- Create: `models/marts/fct_transporte_mensal.sql`
- Delete: `models/marts/fct_voos_mensal.sql`, `models/marts/fct_carga_mensal.sql`
- Modify: `models/marts/schema.yml` (substitui os blocos das duas fatos, que hoje estão com indentação errada, por um bloco `fct_transporte_mensal` no nível de `models`)

**Interfaces:**
- Consumes: `chave_tempo`, `chave_aeroporto`, `chave_empresa()`, `data_do_mes(ano, mes)`; `dim_tempo.sk_tempo`, `dim_aeroporto.sk_aeroporto`, `dim_empresa.sk_empresa`.
- Produces: `fct_transporte_mensal` com colunas, nesta ordem: `sk_empresa, sk_tempo, sk_aeroporto_origem, sk_aeroporto_destino, natureza, grupo_de_voo, decolagens, horas_voadas, passageiros_pagos, passageiros_gratis, distancia_voada_km, carga_paga_kg, carga_gratis_kg, correio_kg, bagagem_kg`.

- [ ] **Step 1: Escrever os testes** no bloco `fct_transporte_mensal`:
  - modelo: `dbt_utils.unique_combination_of_columns` com as 6 colunas do grão
  - `sk_empresa`, `sk_tempo`, `sk_aeroporto_origem`, `sk_aeroporto_destino`: `not_null` + `relationships` (para `dim_empresa.sk_empresa`, `dim_tempo.sk_tempo`, `dim_aeroporto.sk_aeroporto` ×2)
  - as 9 medidas: `dbt_utils.expression_is_true` `">= 0"` (mesmo formato `arguments:` já usado no arquivo)
- [ ] **Step 2: Rodar e ver falhar** — `DBT test --select fct_transporte_mensal` → erro de modelo inexistente.
- [ ] **Step 3: Implementar** `fct_transporte_mensal.sql` no padrão de `fct_voos_mensal.sql`: `sk_tempo` = `{{ chave_tempo(data_do_mes('ano', 'mes')) }}`; aeroportos via `chave_aeroporto('aeroporto_de_origem_sigla')` / `('aeroporto_de_destino_sigla')`; filtro incremental `where <sk_tempo> >= (select max(sk_tempo) from {{ this }})`. Apagar os dois `.sql` antigos.
- [ ] **Step 4: Rodar e ver passar** — `DBT build --full-refresh --select +fct_transporte_mensal` → todos PASS.
- [ ] **Step 5: Comparar com as fatos antigas** (ainda presentes no banco) via `DBT show --inline`:
  - `count(*)` de `fct_transporte_mensal` = `1106138`
  - para cada medida, `sum(nova) = sum(antiga)` (voos vs `dbt_anac.fct_voos_mensal`, carga vs `dbt_anac.fct_carga_mensal`) → todas iguais
- [ ] **Step 6: Incremental idempotente** — `DBT run --select fct_transporte_mensal` (sem full refresh), depois `count(*)` → continua `1106138`.
- [ ] **Step 7: Commit**
  ```bash
  git add -A models/marts/
  git commit -m "feat(dbt): une fatos de voos e carga em fct_transporte_mensal com chaves substitutas"
  ```

### Task 3: Análises e documentação

**Files:**
- Modify: `analyses/apresentacao.sql`, `docs/matriz_barramento.md`
- Add to commit: `docs/superpowers/specs/2026-12-01-fato-unica-chaves-substitutas-design.md`, este plano

**Interfaces:**
- Consumes: `fct_transporte_mensal` e as chaves da Task 2.

- [ ] **Step 1: Atualizar `apresentacao.sql`** — `fct_voos_mensal` → `fct_transporte_mensal`; joins `f.sk_tempo = t.sk_tempo`, `f.sk_aeroporto_origem = o.sk_aeroporto`, `f.sk_aeroporto_destino = d.sk_aeroporto`. Manter as 5 consultas e os comentários.
- [ ] **Step 2: Verificar** — rodar a consulta 1 e a 3 pelo `DBT show --inline` (com `dbt_anac.` explícito, como no arquivo) → retornam linhas, sem erro.
- [ ] **Step 3: Atualizar `matriz_barramento.md`** — uma fato `fct_transporte_mensal` com as 9 medidas; chaves das dimensões `sk_tempo`, `sk_empresa`, `sk_aeroporto`; adicionar seção "Limpeza" com o comando para o usuário rodar:
  ```sql
  drop table if exists dbt_anac.fct_voos_mensal, dbt_anac.fct_carga_mensal;
  ```
- [ ] **Step 4: Rodar a suíte toda** — `DBT build` → todos PASS.
- [ ] **Step 5: Commit**
  ```bash
  git add analyses/apresentacao.sql docs/
  git commit -m "docs: atualiza analises e matriz de barramento para fct_transporte_mensal"
  ```
