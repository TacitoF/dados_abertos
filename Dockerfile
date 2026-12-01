# Imagem do dbt com o projeto. Versões iguais às do ambiente de desenvolvimento.
FROM python:3.12-slim

RUN pip install --no-cache-dir dbt-core==1.12.7 dbt-postgres==1.11.0

WORKDIR /app
COPY . .
RUN dbt deps

# perfil do Docker: lê host, usuário e senha das variáveis de ambiente (ver docker/profiles.yml)
ENV DBT_PROFILES_DIR=/app/docker

ENTRYPOINT ["dbt"]
CMD ["build"]
