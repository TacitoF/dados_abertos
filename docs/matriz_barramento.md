# Matriz de barramento: ANAC transporte aéreo

## Processos (fatos)

| Processo | Grão | Medidas |
|---|---|---|
| fct_voos_mensal | empresa × mês × rota (origem e destino) × natureza × grupo de voo | decolagens, horas_voadas, passageiros_pagos, passageiros_gratis, distancia_voada_km |
| fct_carga_mensal | mesmo grão de fct_voos_mensal | carga_paga_kg, carga_gratis_kg, correio_kg, bagagem_kg |

## Matriz

| Processo | dim_tempo | dim_empresa | dim_aeroporto (origem) | dim_aeroporto (destino) |
|---|:-:|:-:|:-:|:-:|
| fct_voos_mensal | ✓ | ✓ | ✓ | ✓ |
| fct_carga_mensal | ✓ | ✓ | ✓ | ✓ |

## Dimensões conformadas

- **dim_tempo** (chave: `data`): compartilhada pelas duas fatos. Permite comparar voos e carga no mesmo mês.
- **dim_empresa** (chave: `sk_empresa`): gerada com a mesma regra nas duas fatos, então a mesma empresa tem a mesma chave.
- **dim_aeroporto** (chave: `sigla`): usada duas vezes em cada fato, como origem e destino (dimensão de papel duplo).

## Atributos degenerados

- `natureza` e `grupo_de_voo` ficam direto na fato, porque não têm atributos próprios que justifiquem uma dimensão.

## Regra para novos processos

Qualquer nova fato deve reutilizar `dim_tempo`, `dim_empresa` e `dim_aeroporto`. Não criar dimensões paralelas com os mesmos dados.