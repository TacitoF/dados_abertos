-- 1) Passageiros pagos por ano
-- Anos completos entram inteiros; 2026 entra só até outubro.
select
    t.ano,
    sum(f.passageiros_pagos) as passageiros_pagos
from dbt_anac.fct_transporte_mensal f
-- join com a dimensão de tempo para obter ano e mês de cada linha da fato
join dbt_anac.dim_tempo t on f.sk_tempo = t.sk_tempo
-- mantém todos os meses de anos fechados e só jan–out de 2026
where t.ano < 2026 or t.mes <= 10
-- agrupa a soma por ano
group by t.ano
order by t.ano;


-- 2) Top 10 empresas por passageiros pagos
select
    d.empresa_nome,
    d.empresa_nacionalidade,
    sum(f.passageiros_pagos) as passageiros_pagos
from dbt_anac.fct_transporte_mensal f
-- join com a dimensão empresa para trazer nome e nacionalidade
join dbt_anac.dim_empresa d on f.sk_empresa = d.sk_empresa
-- join com a dimensão de tempo para aplicar o filtro de período
join dbt_anac.dim_tempo t on f.sk_tempo = t.sk_tempo
-- mesmo filtro: anos fechados completos e 2026 até outubro
where t.ano < 2026 or t.mes <= 10
-- agrupa por empresa (nome + nacionalidade, que vêm da dimensão)
group by d.empresa_nome, d.empresa_nacionalidade
-- ordena do maior para o menor, com nulos no fim
order by passageiros_pagos desc nulls last
-- retorna só as 10 primeiras
limit 10;


-- 3) Top 10 rotas (origem → destino) por decolagens
select
    o.nome as aeroporto_origem,
    o.uf as uf_origem,
    d.nome as aeroporto_destino,
    d.uf as uf_destino,
    sum(f.decolagens) as decolagens
from dbt_anac.fct_transporte_mensal f
-- dim_aeroporto entra duas vezes (papel de origem e de destino): alias o e d
join dbt_anac.dim_aeroporto o on f.sk_aeroporto_origem = o.sk_aeroporto
join dbt_anac.dim_aeroporto d on f.sk_aeroporto_destino = d.sk_aeroporto
join dbt_anac.dim_tempo t on f.sk_tempo = t.sk_tempo
-- mesmo filtro de período
where t.ano < 2026 or t.mes <= 10
-- agrupa pelas quatro colunas de texto (1 a 4 são as colunas do select)
group by 1, 2, 3, 4
-- ordena pelas decolagens, com nulos no fim
order by decolagens desc nulls last
limit 10;

-- 4) Participação por natureza e grupo de voo (passageiros pagos)
-- Mostra quanto cada combinação representa do total de passageiros pagos.
select
    f.natureza,
    f.grupo_de_voo,
    -- soma de passageiros pagos de cada combinação natureza + grupo
    sum(f.passageiros_pagos) as passageiros_pagos,
    -- percentual: o valor do grupo dividido pelo total geral (window function)
    round(100.0 * sum(f.passageiros_pagos) / sum(sum(f.passageiros_pagos)) over (), 2) as pct
from dbt_anac.fct_transporte_mensal f
-- join com a dimensão de tempo para aplicar o filtro de período
join dbt_anac.dim_tempo t on f.sk_tempo = t.sk_tempo
-- anos fechados completos e 2026 até outubro
where t.ano < 2026 or t.mes <= 10
-- agrupa por natureza e grupo de voo
group by 1, 2
-- ordena do maior para o menor, com nulos no fim
order by passageiros_pagos desc nulls last;


-- 5) Comparação justa: 2025 x 2026, ambos só jan–out
select
    t.ano,
    sum(f.passageiros_pagos) as passageiros_pagos
from dbt_anac.fct_transporte_mensal f
join dbt_anac.dim_tempo t on f.sk_tempo = t.sk_tempo
where t.ano in (2025, 2026)
  and t.mes <= 10
group by t.ano
order by t.ano;

