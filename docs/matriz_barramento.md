# Matriz de barramento: ANAC transporte aéreo

## Processos (fatos)

| Processo | Grão | Medidas |
|---|---|---|
| fct_transporte_mensal | empresa × mês × rota (origem e destino) × natureza × grupo de voo | decolagens, horas_voadas, passageiros_pagos, passageiros_gratis, distancia_voada_km, carga_paga_kg, carga_gratis_kg, correio_kg, bagagem_kg |

Voos e carga ficam na mesma fato porque têm o mesmo grão e a mesma origem (`stg_anac_voos`). Mantê-los separados repetiria as mesmas seis colunas de chave em duas tabelas com o mesmo número de linhas.

## Matriz

| Processo | dim_tempo | dim_empresa | dim_aeroporto (origem) | dim_aeroporto (destino) |
|---|:-:|:-:|:-:|:-:|
| fct_transporte_mensal | ✓ | ✓ | ✓ | ✓ |

## Dimensões conformadas

A fato referencia as dimensões só por chaves substitutas. Atributos e chaves naturais (sigla, data) ficam apenas nas dimensões.

- **dim_tempo** (chave: `sk_tempo`, inteiro `AAAAMMDD`, macro `chave_tempo`): grão diário. A fato aponta para o 1º dia do mês.
- **dim_empresa** (chave: `sk_empresa`, macro `chave_empresa`).
- **dim_aeroporto** (chave: `sk_aeroporto`, hash da sigla, macro `chave_aeroporto`): usada duas vezes na fato, como `sk_aeroporto_origem` e `sk_aeroporto_destino` (dimensão de papel duplo).

As macros são as mesmas na dimensão e na fato, então a mesma entidade sempre recebe a mesma chave.

## Atributos degenerados

- `natureza` e `grupo_de_voo` ficam direto na fato, porque não têm atributos próprios que justifiquem uma dimensão.

## Regra para novos processos

Qualquer nova fato deve reutilizar `dim_tempo`, `dim_empresa` e `dim_aeroporto` pelas chaves substitutas, gerando-as com as macros `chave_*`. Não criar dimensões paralelas com os mesmos dados.

## Limpeza

As fatos antigas `fct_voos_mensal` e `fct_carga_mensal` foram substituídas por `fct_transporte_mensal` e não são mais geradas pelo dbt. Para removê-las do banco:

```sql
drop table if exists dbt_anac.fct_voos_mensal, dbt_anac.fct_carga_mensal;
```
