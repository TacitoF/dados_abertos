{% macro chave_tempo(data) %}

    -- chave inteira no formato AAAAMMDD (ex.: 20260101), ordenável
    cast(to_char({{ data }}, 'YYYYMMDD') as int)

{% endmacro %}
