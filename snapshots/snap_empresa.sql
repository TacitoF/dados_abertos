{% snapshot snap_empresa %}

{{
    config(
        target_schema='snapshots',
        unique_key='empresa_sigla',
        strategy='check',
        check_cols=['empresa_nome', 'empresa_nacionalidade']
    )
}}

select
    empresa_sigla,
    max(empresa_nome) as empresa_nome,
    max(empresa_nacionalidade) as empresa_nacionalidade
from {{ ref('stg_anac_voos') }}
group by empresa_sigla

{% endsnapshot %}