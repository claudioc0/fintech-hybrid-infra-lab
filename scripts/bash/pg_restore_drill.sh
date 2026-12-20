#!/usr/bin/env bash
# ==============================================================================
# Script: pg_restore_drill.sh
# Objetivo: Executa teste automatizado de restauração (DR Drill) no último backup,
#           valida checksum SHA-256, restaura em banco isolado, confere registros
#           e gera relatório de evidência para auditoria / ISO 27001.
# ==============================================================================
set -euo pipefail

# Compatibilidade Linux nativo, Git Bash e WSL no Windows
DOCKER_CMD="docker"
if ! docker version >/dev/null 2>&1 && command -v docker.exe >/dev/null 2>&1; then
    DOCKER_CMD="docker.exe"
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "${ROOT_DIR}/scripts/bash/lib.sh"
load_env "${ROOT_DIR}/docker-stack/.env"

CONTAINER_NAME="${PG_CONTAINER:-fintech-postgres}"
DB_USER="${POSTGRES_USER:-finops_admin}"
TEST_DB="credit_ops_dr_test"
BACKUP_DIR="${ROOT_DIR}/backups"
REPORT_DIR="${ROOT_DIR}/reports"
DR_REPORT="${REPORT_DIR}/dr_restore_evidence_$(date +%Y%m%d).md"

mkdir -p "${REPORT_DIR}"

LATEST_BACKUP="$(ls -1t "${BACKUP_DIR}"/*.sql.gz 2>/dev/null | head -n 1 || true)"

if [[ -z "${LATEST_BACKUP}" ]]; then
    echo "ERRO: Nenhum arquivo de backup encontrado em ${BACKUP_DIR}. Execute pg_backup_offsite.sh primeiro."
    exit 1
fi

START_TS="$(date +%s)"
HASH_STATUS="NÃO VERIFICADO"
RESTORE_STATUS="FALHA"
ROW_COUNT="não apurado"

psql_exec() {
    "${DOCKER_CMD}" exec -i "${CONTAINER_NAME}" psql -v ON_ERROR_STOP=1 -U "${DB_USER}" "$@"
}

# Executado em qualquer saída: remove o banco temporário e registra o resultado real.
finish() {
    local exit_code=$?
    psql_exec -d postgres -c "DROP DATABASE IF EXISTS ${TEST_DB};" </dev/null >/dev/null 2>&1 || true
    cat > "${DR_REPORT}" <<EOF
# Evidência de Teste de Restauração de Backup (DR Drill)

- **Data/Hora do Teste:** $(date '+%Y-%m-%d %H:%M:%S')
- **Arquivo Testado:** \`$(basename "${LATEST_BACKUP}")\`
- **Validação de Hash SHA-256:** ${HASH_STATUS}
- **Banco Temporário de Validação:** \`${TEST_DB}\`
- **Registros Validados (\`carteiras_credito\`):** ${ROW_COUNT}
- **Duração do Teste:** $(( $(date +%s) - START_TS )) segundos
- **Status Final:** ${RESTORE_STATUS}
EOF
    echo "Evidência salva em: ${DR_REPORT}"
    exit "${exit_code}"
}
trap finish EXIT

echo "==> Validando integridade SHA-256 de: $(basename "${LATEST_BACKUP}")"
if [[ ! -f "${LATEST_BACKUP}.sha256" ]]; then
    HASH_STATUS="REPROVADA (arquivo .sha256 ausente)"
    echo "ERRO: ${LATEST_BACKUP}.sha256 não encontrado."
    exit 1
fi
if [[ "$(awk '{print $1}' "${LATEST_BACKUP}.sha256")" != "$(sha256_of "${LATEST_BACKUP}")" ]]; then
    HASH_STATUS="REPROVADA (hash divergente)"
    echo "ERRO: hash SHA-256 não confere."
    exit 1
fi
HASH_STATUS="APROVADA"

echo "==> Criando banco temporário '${TEST_DB}' para teste de restore..."
psql_exec -d postgres -c "DROP DATABASE IF EXISTS ${TEST_DB};" </dev/null >/dev/null
psql_exec -d postgres -c "CREATE DATABASE ${TEST_DB};" </dev/null >/dev/null

echo "==> Restaurando dump no banco temporário..."
gunzip -c "${LATEST_BACKUP}" | psql_exec -d "${TEST_DB}" >/dev/null

ROW_COUNT="$(psql_exec -d "${TEST_DB}" -tAc "SELECT COUNT(*) FROM carteiras_credito;" </dev/null | tr -d '\r')"
RESTORE_STATUS="SUCESSO"

echo "SUCESSO: Teste de restore validado (${ROW_COUNT} registros)."
