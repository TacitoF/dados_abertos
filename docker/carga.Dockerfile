# Imagem da carga: cliente psql (da imagem do Postgres) + curl para baixar o CSV da ANAC.
FROM postgres:16

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY carga.sh /usr/local/bin/carga.sh

ENTRYPOINT ["bash", "/usr/local/bin/carga.sh"]
