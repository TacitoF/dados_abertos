#!/usr/bin/env bash
# Carrega o CSV da ANAC em raw_anac.dados_estatisticos.
#
# Usa /dados/Dados_Estatisticos.csv se existir; senão baixa o arquivo do site da ANAC.
# A carga é completa e roda numa transação só: se algo falhar, a tabela anterior fica intacta.
# Conexão via variáveis padrão do psql: PGHOST, PGUSER, PGPASSWORD, PGDATABASE.
set -euo pipefail

URL_CSV="${URL_CSV:-https://sistemas.anac.gov.br/dadosabertos/Voos%20e%20opera%C3%A7%C3%B5es%20a%C3%A9reas/Dados%20Estat%C3%ADsticos%20do%20Transporte%20A%C3%A9reo/Dados_Estatisticos.csv}"
ARQUIVO_LOCAL="${ARQUIVO_LOCAL:-/dados/Dados_Estatisticos.csv}"

if [ -f "$ARQUIVO_LOCAL" ]; then
    arquivo="$ARQUIVO_LOCAL"
    echo "Usando o CSV local: $arquivo"
else
    arquivo="$(mktemp)"
    echo "Baixando o CSV da ANAC (cerca de 360 MB)..."
    curl -fL --retry 3 -o "$arquivo" "$URL_CSV"
fi

# A 1ª linha do arquivo é "Atualizado em: ..." e a 2ª é o cabeçalho.
cabecalho="$(sed -n '2p' "$arquivo" | tr -d '"\r' | tr '[:upper:]' '[:lower:]')"

# Os nomes vêm do arquivo, então só aceita identificadores simples.
colunas=""        # "nome varchar, ..." para criar a tabela
lista=""          # "nome, ..." para o \copy mapear por nome, não por posição
novas=""          # colunas que a ANAC possa ter acrescentado depois da 1ª carga
IFS=';' read -ra nomes <<< "$cabecalho"
for nome in "${nomes[@]}"; do
    if [[ ! "$nome" =~ ^[a-z_][a-z0-9_]*$ ]]; then
        echo "Nome de coluna inesperado no cabeçalho: '$nome'" >&2
        exit 1
    fi
    colunas="${colunas:+$colunas, }$nome varchar"
    lista="${lista:+$lista, }$nome"
    novas="${novas}alter table raw_anac.dados_estatisticos add column if not exists $nome varchar;"$'\n'
done
echo "Cabeçalho com ${#nomes[@]} colunas."

# Se a ANAC mudar a ordem das colunas, a lista no \copy mantém cada valor na coluna certa.
# Coluna nova é acrescentada; coluna que sumir do arquivo fica nula.
sql="$(mktemp)"
cat > "$sql" <<SQL
set client_min_messages = warning;
create schema if not exists raw_anac;
create table if not exists raw_anac.dados_estatisticos ($colunas);
$novas
truncate raw_anac.dados_estatisticos;
\copy raw_anac.dados_estatisticos ($lista) from pstdin with (format csv, header true, delimiter ';', encoding 'UTF8')
select count(*) as linhas_carregadas from raw_anac.dados_estatisticos;
SQL

# Pula a 1ª linha; o cabeçalho é descartado pelo "header true" do \copy.
tail -n +2 "$arquivo" | psql -v ON_ERROR_STOP=1 --single-transaction -f "$sql"
echo "Carga concluída."
