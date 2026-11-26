-- Fato de carga mensal: uma linha por empresa, mês, rota e tipo de voo
{{
    config(
        materialized='incremental',
        unique_key=['sk_empresa', 'data', 'aeroporto_de_origem_sigla', 'aeroporto_de_destino_sigla', 'natureza', 'grupo_de_voo'],
        incremental_strategy='delete+insert'
    )
}}

select
    -- chave da empresa, gerada do mesmo jeito que na dim_empresa
    {{ dbt_utils.generate_surrogate_key(['empresa_sigla', 'empresa_nome']) }} as sk_empresa,
    -- primeiro dia do mês, para casar com dim_tempo.data
    {{ data_do_mes('ano', 'mes') }} as data,
    aeroporto_de_origem_sigla,
    aeroporto_de_destino_sigla,
    natureza,
    grupo_de_voo,
    -- medidas de carga
    carga_paga_kg,
    carga_gratis_kg,
    correio_kg,
    bagagem_kg
from {{ ref('stg_anac_voos') }}

-- em execuções incrementais, reprocessa só a partir do último mês carregado
{% if is_incremental() %}
where {{ data_do_mes('ano', 'mes') }} >= (select max(data) from {{ this }})
{% endif %}