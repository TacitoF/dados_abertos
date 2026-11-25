{{ config(materialized='table') }}

with meses as (
    {{ dbt_utils.date_spine(
        datepart="month",
        start_date="cast('2000-01-01' as date)",
        end_date="cast('2027-01-01' as date)"
    ) }}
)

select
    cast(date_month as date) as data,
    extract(year from date_month)::int as ano,
    extract(month from date_month)::int as mes,
    extract(quarter from date_month)::int as trimestre
from meses