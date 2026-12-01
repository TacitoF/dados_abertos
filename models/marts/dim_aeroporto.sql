{{ config(materialized='table') }}

with origem as (
    select
        aeroporto_de_origem_sigla as sigla,
        aeroporto_de_origem_nome as nome,
        aeroporto_de_origem_uf as uf,
        aeroporto_de_origem_regiao as regiao,
        aeroporto_de_origem_pais as pais,
        aeroporto_de_origem_continente as continente
    from {{ ref('stg_anac_voos') }}
),

destino as (
    select
        aeroporto_de_destino_sigla as sigla,
        aeroporto_de_destino_nome as nome,
        aeroporto_de_destino_uf as uf,
        aeroporto_de_destino_regiao as regiao,
        aeroporto_de_destino_pais as pais,
        aeroporto_de_destino_continente as continente
    from {{ ref('stg_anac_voos') }}
),

todos as (
    select * from origem
    union all
    select * from destino
)

select
    {{ chave_aeroporto('sigla') }} as sk_aeroporto,
    sigla,
    max(nome) as nome,
    max(uf) as uf,
    max(regiao) as regiao,
    max(pais) as pais,
    max(continente) as continente
from todos
group by sigla