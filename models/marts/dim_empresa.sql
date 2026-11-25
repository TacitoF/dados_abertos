{{ config(materialized='table') }}

select
    {{ dbt_utils.generate_surrogate_key(['empresa_sigla', 'empresa_nome']) }} as sk_empresa,
    empresa_sigla,
    empresa_nome,
    max(empresa_nacionalidade) as empresa_nacionalidade
from {{ ref('stg_anac_voos') }}
group by empresa_sigla, empresa_nome