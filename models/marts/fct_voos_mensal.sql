{{ config(
    materialized='incremental',
    unique_key=['data', 'sk_empresa', 'aeroporto_de_origem_sigla', 'aeroporto_de_destino_sigla', 'natureza', 'grupo_de_voo'],
    incremental_strategy='delete+insert'
) }}

select
    {{ dbt_utils.generate_surrogate_key(['empresa_sigla', 'empresa_nome']) }} as sk_empresa,
    {{ data_do_mes('ano', 'mes') }} as data,
    aeroporto_de_origem_sigla,
    aeroporto_de_destino_sigla,
    natureza,
    grupo_de_voo,
    decolagens,
    horas_voadas,
    passageiros_pagos,
    passageiros_gratis,
    distancia_voada_km
from {{ ref('stg_anac_voos') }}

{% if is_incremental() %}
where {{ data_do_mes('ano', 'mes') }} >= (select max(data) from {{ this }})
{% endif %}