{% macro gerar_dim_tempo(data_inicio, data_fim, granularidade='month') %}

with calendario as (

    {{ dbt_utils.date_spine(
        datepart=granularidade,
        start_date="cast('" ~ data_inicio ~ "' as date)",
        end_date="cast('" ~ data_fim ~ "' as date)"
    ) }}

)

select
    {{ chave_tempo('date_' ~ granularidade) }} as sk_tempo,
    cast(date_{{ granularidade }} as date) as data,
    extract(year from date_{{ granularidade }})::int as ano,
    extract(month from date_{{ granularidade }})::int as mes,
    extract(quarter from date_{{ granularidade }})::int as trimestre

from calendario

{% endmacro %}