# Deploy com Docker Compose: plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Um `docker compose` que sobe Postgres, carrega o CSV da ANAC em `raw_anac.dados_estatisticos` e roda `dbt build`, reproduzível do zero.

**Architecture:** O Compose tem quatro serviços. `postgres` (imagem oficial, com volume). `carga` (imagem `postgres:16` com curl e um script bash que baixa o CSV ou usa um local e faz o `\copy` numa transação). `dbt` (imagem Python com o dbt fixo e o projeto copiado). `docs` (a mesma imagem, servindo o `dbt docs`). As senhas vêm de `.env`.

**Tech Stack:** Docker Engine 29 com Compose v5, `postgres:16`, `python:3.12-slim`, dbt-core 1.12.7, dbt-postgres 1.11.0, bash.

**Spec:** `docs/superpowers/specs/2026-12-01-deploy-docker-design.md`

## Global Constraints

- Versões fixas: `dbt-core==1.12.7`, `dbt-postgres==1.11.0`, `postgres:16`, `python:3.12-slim`.
- Porta do host do Postgres do Compose: `${POSTGRES_PORTA:-5433}`. Nunca usar 5432, que é a do Postgres local.
- Banco `analytics`, schema bruto `raw_anac`, tabela `dados_estatisticos`, schema dbt `dbt_anac`, perfil `dados_abertos`.
- URL do CSV: `https://sistemas.anac.gov.br/dadosabertos/Voos%20e%20opera%C3%A7%C3%B5es%20a%C3%A9reas/Dados%20Estat%C3%ADsticos%20do%20Transporte%20A%C3%A9reo/Dados_Estatisticos.csv`
- CSV: a 1ª linha é "Atualizado em: ...", a 2ª é o cabeçalho com aspas, o separador é `;` e o encoding é UTF-8.
- Nenhuma senha versionada: o `.env` fica ignorado e o repositório leva só o `.env.example`.
- O fluxo atual (`~/dbt-venv` + `~/.dbt/profiles.yml` + Postgres local) não pode ser alterado.
- No host, os comandos docker rodam via `sg docker -c "..."`, porque o shell do agente ainda não tem o grupo `docker`.
- Valor de referência: 1.106.138 linhas na tabela bruta e em `fct_transporte_mensal`.

## Review Focus

- **Rodar a carga duas vezes:** a tabela bruta não pode ficar com linhas duplicadas.
- **Falha no meio da carga (download cortado, CSV inválido):** a tabela anterior tem que ficar intacta, porque tudo roda numa transação só (`psql -1`) com `ON_ERROR_STOP`.
- **Ordem de subida:** `carga` e `dbt` não podem tentar conectar antes de o Postgres aceitar conexões (healthcheck + `depends_on: condition: service_healthy`).
- **Tabela bruta com a view `stg_anac_voos` dependente:** a carga não pode usar `drop table`, porque quebraria na segunda execução. Usa `create table if not exists` + `truncate`.
- **Segredos na imagem:** `.dockerignore` exclui `.env`, `dados/`, `target/`, `logs/`, `dbt_packages/` e `.git`.

---

### Task 1: Postgres e carga dos dados brutos

**Files:**
- Create: `.env.example`, `docker-compose.yml` (serviços `postgres` e `carga`), `docker/carga.Dockerfile`, `docker/carga.sh`
- Modify: `.gitignore` (adiciona `dados/`)

**Interfaces:**
- Produces: o serviço `postgres` (host `postgres`, porta interna 5432) com healthcheck. As variáveis `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` e `POSTGRES_PORTA` vêm do `.env`. O volume é `pgdata`. A tabela `raw_anac.dados_estatisticos` (38 colunas `varchar` em minúsculas) fica carregada.

- [ ] **Step 1: Preparar o ambiente de teste.** Gerar um `.env` a partir do `.env.example` com uma senha de teste aleatória (`openssl rand -hex 16`). Criar o hard link `dados/Dados_Estatisticos.csv` para `~/Downloads/Dados_Estatisticos.csv` (mesmo disco, sem cópia).

- [ ] **Step 2: Teste que falha.** Escrever o `docker-compose.yml` só com o serviço `postgres` e rodar:
  `sg docker -c "docker compose up -d --wait postgres && docker compose exec -T postgres psql -U \$POSTGRES_USER -d analytics -tAc 'select count(*) from raw_anac.dados_estatisticos'"`. Com o `.env` carregado, o comando vira `set -a; . ./.env; set +a; ...`.
  Expected: FAIL com `relation "raw_anac.dados_estatisticos" does not exist`.

- [ ] **Step 3: Implementar `docker/carga.sh` e `docker/carga.Dockerfile` e adicionar o serviço `carga`.**
  - **`carga.Dockerfile`:** `FROM postgres:16`, instala `curl` e copia o script.
  - **`carga.sh`:** usa `set -euo pipefail`. O arquivo é `/dados/Dados_Estatisticos.csv` se existir; senão o script baixa a `URL_CSV` com `curl -fL` para `/tmp`.
  - **Cabeçalho:** sai da 2ª linha, em minúsculas, sem aspas nem `\r`, e vira `coluna varchar`.
  - **Carga:** `tail -n +2 "$arq" | psql -v ON_ERROR_STOP=1 -1 -f <sql>`. O SQL tem `create schema if not exists raw_anac`, `create table if not exists ...`, `truncate` e `\copy raw_anac.dados_estatisticos from pstdin with (format csv, header true, delimiter ';', encoding 'UTF8')`.
  - **Serviço `carga`:** a conexão vem de `PGHOST=postgres` e de `PGUSER`, `PGPASSWORD` e `PGDATABASE` tirados do `.env`. Monta `./dados:/dados:ro`, depende do `postgres` saudável e usa `profiles: ["ferramentas"]`, para não subir com `up`.

- [ ] **Step 4: O teste passa.** Rodar `docker compose run --rm carga` e depois a contagem do Step 2.
  Expected: `1106138`.

- [ ] **Step 5: Idempotência.** Rodar a carga de novo e contar. Conferir também que existem 38 colunas (`select count(*) from information_schema.columns where table_schema='raw_anac' and table_name='dados_estatisticos'`).
  Expected: `1106138` e `38`.

- [ ] **Step 6: Commit**
  ```bash
  git add .env.example docker-compose.yml docker/carga.Dockerfile docker/carga.sh .gitignore
  git commit -m "feat(docker): postgres e carga automatica do CSV da ANAC"
  ```

### Task 2: Imagem do dbt e serviços `dbt` e `docs`

**Files:**
- Create: `Dockerfile`, `.dockerignore`, `docker/profiles.yml`
- Modify: `docker-compose.yml` (serviços `dbt` e `docs`)

**Interfaces:**
- Consumes: o serviço `postgres` e as variáveis do `.env` da Task 1, com a tabela bruta já carregada.
- Produces: `docker compose run --rm dbt [comando dbt]`, com padrão `build`, e `docker compose up -d docs` em http://localhost:8080.

- [ ] **Step 1: Teste que falha.**
  `sg docker -c "docker compose run --rm dbt build"`
  Expected: FAIL com `no such service: dbt`.

- [ ] **Step 2: Implementar.**
  - **`Dockerfile`:** `python:3.12-slim`, `pip install --no-cache-dir dbt-core==1.12.7 dbt-postgres==1.11.0`, `WORKDIR /app`, `COPY . .`, `RUN dbt deps`, `ENV DBT_PROFILES_DIR=/app/docker`, `ENTRYPOINT ["dbt"]`, `CMD ["build"]`.
  - **`docker/profiles.yml`:** perfil `dados_abertos`, alvo `docker`. Lê host, user, password e dbname via `env_var('POSTGRES_HOST', 'postgres')`, `env_var('POSTGRES_USER')` e afins. Porta 5432, schema `dbt_anac`, threads 4.
  - **`.dockerignore`:** os itens do Review Focus mais `.superpowers/`.
  - **Serviço `dbt`:** `build: .`, `env_file: .env`, depende do `postgres` saudável, `profiles: ["ferramentas"]`.
  - **Serviço `docs`:** mesma imagem, `entrypoint: ["sh","-c"]` e `command: ["dbt docs generate && dbt docs serve --host 0.0.0.0 --port 8080 --no-browser"]`, porta `8080:8080`, `profiles: ["docs"]`.

- [ ] **Step 3: O teste passa.** Rodar `docker compose run --rm dbt build` e contar `dbt_anac.fct_transporte_mensal`.
  Expected: o resumo termina com `ERROR=0` e todos os nós em PASS ou OK, e a contagem dá `1106138`.

- [ ] **Step 4: Idempotência e docs.** Rodar `docker compose run --rm dbt build` de novo e contar a fato. Depois rodar `docker compose --profile docs up -d docs` e `curl -sf http://localhost:8080 >/dev/null`.
  Expected: `ERROR=0`, `1106138` e o curl com sucesso. Derrubar o `docs` em seguida.

- [ ] **Step 5: Commit**
  ```bash
  git add Dockerfile .dockerignore docker/profiles.yml docker-compose.yml
  git commit -m "feat(docker): imagem do dbt e servicos dbt e docs"
  ```

### Task 3: README e verificação do zero

**Files:**
- Modify: `README.md` (substitui o texto padrão do dbt)

- [ ] **Step 1: Reescrever o `README.md`** em português.
  - O que é o projeto: ANAC, modelo estrela.
  - Pré-requisito: Docker com Compose.
  - Os comandos de uso do spec, com os `--profile` corretos.
  - Como usar um CSV local em `dados/`.
  - Uma nota de que o fluxo com venv continua valendo.

- [ ] **Step 2: Verificação do zero.** Rodar `docker compose --profile ferramentas --profile docs down -v`. Depois seguir o README ao pé da letra: `up -d postgres`, `run --rm carga`, `run --rm dbt`.
  Expected: carga com `1106138`, dbt com `ERROR=0` e fato com `1106138`.

- [ ] **Step 3: Conferir que nenhum segredo entrou no git.** Rodar `git status --porcelain` e `git check-ignore .env dados/Dados_Estatisticos.csv`.
  Expected: `.env` e `dados/` aparecem como ignorados e nenhum dos dois está staged.

- [ ] **Step 4: Commit**
  ```bash
  git add README.md
  git commit -m "docs: README com instrucoes de deploy via Docker"
  ```
