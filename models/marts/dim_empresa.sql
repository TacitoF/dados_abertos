{{ config(materialized='table') }}

select
    {{ chave_empresa() }} as sk_empresa,
    empresa_sigla,
    empresa_nome,
    max(empresa_nacionalidade) as empresa_nacionalidade
from {{ ref('stg_anac_voos') }}
group by empresa_sigla, empresa_nome