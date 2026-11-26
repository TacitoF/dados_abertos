{% macro chave_empresa() %}

    {{ dbt_utils.generate_surrogate_key([
        'empresa_sigla',
        'empresa_nome'
    ]) }}

{% endmacro %}