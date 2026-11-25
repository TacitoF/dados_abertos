{% macro converter_numero(coluna, tipo='int') %}
    cast(replace(nullif({{ coluna }}, ''), ',', '.') as {{ tipo }})
{% endmacro %}