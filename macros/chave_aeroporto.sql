{% macro chave_aeroporto(coluna) %}

    {{ dbt_utils.generate_surrogate_key([coluna]) }}

{% endmacro %}
