# Fato única com chaves substitutas

## Por quê

Pedido do chefe: a fato não deve guardar colunas que já existem nas dimensões, e as duas fatos repetem várias colunas. Hoje `fct_voos_mensal` e `fct_carga_mensal` usam as chaves naturais `data` (de `dim_tempo`) e `aeroporto_de_*_sigla` (de `dim_aeroporto`), e têm grão, origem, chaves e lógica incremental idênticos (1.106.138 linhas cada, uma por combinação na staging).

## Objetivos

- Fato referencia as dimensões só por chaves substitutas.
- Uma única fato com as medidas de voos e de carga.

## Fora do escopo

- Deploy com Docker (próxima etapa, desenho próprio).
- Remover as tabelas antigas do banco: o comando fica documentado, quem executa é o usuário.

## Abordagens

- **A (escolhida):** uma fato `fct_transporte_mensal`, fatos antigas removidas do projeto.
- B: a mesma fato, mantendo as antigas como views de compatibilidade. Descartada: nada fora do repositório consulta as fatos antigas.
- Manter duas fatos só trocando as chaves: descartada, não atende o pedido de unir.

## Desenho

- **`dim_tempo`**: ganha `sk_tempo` inteiro `AAAAMMDD` (ex.: 20260101), gerado na macro `gerar_dim_tempo`. Mantém `data`, `ano`, `mes`, `trimestre`. Grão diário (mudança já feita pelo usuário) é mantido.
- **`dim_aeroporto`**: ganha `sk_aeroporto`, hash do `dbt_utils.generate_surrogate_key` sobre `sigla`, via nova macro `chave_aeroporto(coluna)`, no mesmo padrão de `chave_empresa()`.
- **`fct_transporte_mensal`** (incremental, `delete+insert`):
  - chaves: `sk_empresa`, `sk_tempo`, `sk_aeroporto_origem`, `sk_aeroporto_destino`
  - degenerados: `natureza`, `grupo_de_voo`
  - medidas: `decolagens`, `horas_voadas`, `passageiros_pagos`, `passageiros_gratis`, `distancia_voada_km`, `carga_paga_kg`, `carga_gratis_kg`, `correio_kg`, `bagagem_kg`
  - `unique_key` = as 4 chaves + os 2 degenerados
  - filtro incremental: `sk_tempo >= (select max(sk_tempo) from this)` — funciona porque `AAAAMMDD` é ordenável
  - `sk_tempo` da fato aponta para o 1º dia do mês, via macro nova `chave_tempo(ano, mes)` ou expressão equivalente
- **Removidos**: `fct_voos_mensal.sql`, `fct_carga_mensal.sql`.
- **`schema.yml`**: testes da fato nova (not_null + relationships nas 4 chaves, `>= 0` nas 9 medidas, unicidade da combinação do grão), `unique`/`not_null` em `sk_tempo` e `sk_aeroporto`. Corrige a indentação que hoje impede os testes da fato de carga de rodarem.
- **`analyses/apresentacao.sql`** e **`docs/matriz_barramento.md`**: atualizados para a fato nova e os joins por chave substituta.

## Verificação

`~/dbt-venv/bin/dbt build --full-refresh` passa (o `dbt` global é a versão 2.0 e não suporta Postgres). A fato nova tem 1.106.138 linhas e as somas das medidas batem com as das fatos antigas.

## Decisões minhas (para conferir)

- `sk_tempo` inteiro e `sk_aeroporto` hash, em vez de hash para tudo.
- Hash do aeroporto só sobre `sigla`, que já é a chave única da dimensão.
