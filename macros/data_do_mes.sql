{% macro data_do_mes(ano, mes) %}

    make_date({{ ano }}, {{ mes }}, 1)

{% endmacro %}