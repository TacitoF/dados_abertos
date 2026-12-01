# Deploy com Docker: desenho

## Por quê

O chefe pediu o deploy do projeto usando Docker. Hoje o projeto só roda na máquina do Tácito: o Postgres é local, a tabela bruta foi carregada à mão (download do CSV, `tail -n +2`, `\copy`) e o dbt roda de um venv. O objetivo é que qualquer pessoa com Docker consiga reproduzir o projeto inteiro do zero, com poucos comandos.

## Objetivos

- Um `docker-compose.yml` que sobe banco, carga e dbt.
- A carga dos dados brutos fica automática e reproduzível, sem passo manual.
- Versões do dbt fixas e iguais às usadas hoje (dbt-core 1.12.7, dbt-postgres 1.11.0).
- Nenhuma senha no repositório.

## Fora do escopo

- Agendamento (cron, Airflow). A ANAC atualiza uma vez por mês, e ninguém pediu atualização automática.
- Deploy em nuvem ou servidor remoto.
- Mudanças nos modelos dbt.

## Abordagens

- **A. Compose completo: Postgres, carga e dbt (escolhida).** Reproduz tudo do zero, inclusive para o chefe.
- **B. Só a imagem do dbt, apontando para o Postgres local.** Depende de um banco que só existe na máquina do Tácito, então não reproduz o projeto.
- **C. A com agendamento.** Exagero para dados mensais, sem pedido.

## Desenho

| Serviço | O que faz |
|---|---|
| `postgres` | Imagem `postgres:16`, volume nomeado `pgdata`, porta do host **5433** (a 5432 é do Postgres local), banco `analytics`. |
| `carga` | Baixa `Dados_Estatisticos.csv` da ANAC (URL abaixo) e descarta a 1ª linha ("Atualizado em: ..."). Cria o schema `raw_anac` e a tabela `dados_estatisticos`, com colunas `varchar` geradas a partir do cabeçalho, em minúsculas. Por fim, recarrega a tabela (`truncate` + `\copy`, `delimiter ';'`, `UTF8`). Aceita um CSV local montado em `./dados/` para evitar o download de 362 MB. |
| `dbt` | Imagem própria (`Dockerfile`, Python slim + dbt fixo), com o projeto copiado e `dbt deps` feito no build. Usa um `profiles.yml` do repositório que lê host, usuário e senha de variáveis de ambiente. O comando padrão é `dbt build`. |
| `docs` (opcional) | `dbt docs generate` + `dbt docs serve` em http://localhost:8080. |

URL do CSV, confirmada em 2026-12-01 (200 OK, 362 MB):
`https://sistemas.anac.gov.br/dadosabertos/Voos%20e%20opera%C3%A7%C3%B5es%20a%C3%A9reas/Dados%20Estat%C3%ADsticos%20do%20Transporte%20A%C3%A9reo/Dados_Estatisticos.csv`

Uso:

```
cp .env.example .env              # e define POSTGRES_PASSWORD
docker compose up -d postgres
docker compose run --rm carga
docker compose run --rm dbt       # dbt build
docker compose up -d docs         # opcional
```

- **Segredos:** `.env` (já no `.gitignore`), com `.env.example` versionado.
- **Arquivos novos:** `Dockerfile`, `docker-compose.yml`, `docker/profiles.yml`, `docker/carga.sh`, `.env.example`, `.dockerignore` e uma seção no `README.md`.
- **O que não muda:** o fluxo atual, com o venv e o `~/.dbt/profiles.yml`, continua funcionando.

## Verificação

Do zero, sem volume: subir o `postgres`, rodar a `carga` com o CSV local e conferir 1.106.138 linhas brutas. Depois, rodar o `dbt` com todos os testes passando e conferir 1.106.138 linhas em `fct_transporte_mensal`. Por último, rodar a carga e o dbt de novo para confirmar que repetir não duplica nada.

## Decisões minhas (podem ser revistas)

- `postgres:16` e porta 5433.
- A tabela bruta é criada a partir do cabeçalho do CSV. Assim ela acompanha a ANAC se a ordem das colunas mudar.
- A carga é sempre completa (`truncate` + `\copy`): o arquivo da ANAC traz o histórico inteiro.
