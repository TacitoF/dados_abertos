# Dados abertos ANAC: transporte aéreo

Projeto dbt que transforma os [dados estatísticos do transporte aéreo da ANAC](https://www.gov.br/anac/pt-br/assuntos/dados-e-estatisticas/dados-estatisticos) num modelo estrela no Postgres:

- `fct_transporte_mensal`: voos e carga por empresa, mês, rota, natureza e grupo de voo.
- `dim_tempo`, `dim_empresa` e `dim_aeroporto` (usada para origem e destino).

A modelagem está descrita em [docs/matriz_barramento.md](docs/matriz_barramento.md).

## Rodar com Docker

Pré-requisito: Docker com o plugin Compose (`docker compose version`).

**1. Configurar a senha do banco**

```bash
cp .env.example .env
```

Abra o `.env` e troque `POSTGRES_PASSWORD`. O `.env` não vai para o git.

**2. Subir o banco**

```bash
docker compose up -d postgres
```

O Postgres fica acessível no seu computador na porta 5433 (configurável em `POSTGRES_PORTA`). Os dados ficam no volume `pgdata` e sobrevivem a reinícios.

**3. Carregar os dados brutos da ANAC**

```bash
docker compose run --rm carga
```

Baixa o `Dados_Estatisticos.csv` do site da ANAC (cerca de 360 MB) e recarrega `raw_anac.dados_estatisticos`. Se você já tiver o arquivo, coloque-o em `dados/Dados_Estatisticos.csv` e a carga usa ele em vez de baixar. Pode rodar de novo sempre que a ANAC atualizar: a carga substitui tudo numa transação só, então uma falha não estraga a tabela anterior.

**4. Rodar o dbt**

```bash
docker compose run --rm dbt
```

Roda `dbt build`: modelos, snapshot e testes. Para outro comando, passe-o no fim, por exemplo `docker compose run --rm dbt test`. Depois de alterar os modelos, reconstrua a imagem com `docker compose build dbt`.

**5. Documentação (opcional)**

```bash
docker compose --profile docs up -d --build docs
```

Abra http://localhost:8080. Para parar: `docker compose --profile docs stop docs`.

### Apagar tudo

```bash
docker compose --profile docs down -v
```

Remove os containers e o volume com os dados do banco.

## Rodar sem Docker

O fluxo local continua valendo: dbt-core 1.12.7 com dbt-postgres 1.11.0 num venv e o perfil `dados_abertos` em `~/.dbt/profiles.yml`, apontando para um Postgres com a tabela `raw_anac.dados_estatisticos` carregada.

```bash
dbt deps && dbt build
```
