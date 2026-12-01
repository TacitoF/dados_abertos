-- Fato de transporte aéreo mensal: uma linha por empresa, mês, rota e tipo de voo.
-- Junta as medidas de voos e de carga, que têm o mesmo grão.
-- As dimensões são referenciadas só por chaves substitutas.
{{
    config(
        materialized='incremental',
        unique_key=['sk_empresa', 'sk_tempo', 'sk_aeroporto_origem', 'sk_aeroporto_destino', 'natureza', 'grupo_de_voo'],
        incremental_strategy='delete+insert'
    )
}}

select
    -- chaves das dimensões, geradas pelas mesmas macros usadas nas dimensões
    {{ chave_empresa() }} as sk_empresa,
    -- primeiro dia do mês, no formato AAAAMMDD
    {{ chave_tempo(data_do_mes('ano', 'mes')) }} as sk_tempo,
    {{ chave_aeroporto('aeroporto_de_origem_sigla') }} as sk_aeroporto_origem,
    {{ chave_aeroporto('aeroporto_de_destino_sigla') }} as sk_aeroporto_destino,
    -- atributos degenerados
    natureza,
    grupo_de_voo,
    -- medidas de voos
    decolagens,
    horas_voadas,
    passageiros_pagos,
    passageiros_gratis,
    distancia_voada_km,
    -- medidas de carga
    carga_paga_kg,
    carga_gratis_kg,
    correio_kg,
    bagagem_kg
from {{ ref('stg_anac_voos') }}

-- em execuções incrementais, reprocessa só a partir do último mês carregado
{% if is_incremental() %}
where {{ chave_tempo(data_do_mes('ano', 'mes')) }} >= (select max(sk_tempo) from {{ this }})
{% endif %}
