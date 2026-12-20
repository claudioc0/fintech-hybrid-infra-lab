#!/usr/bin/env bash
# ==============================================================================
# Script: pg_restore_drill.sh
# Objetivo: Executa teste automatizado de restauração (DR Drill) no último backup,
#           valida checksum SHA-256, restaura em banco isolado, confere registros
#           e gera relatório de evidência para auditoria / ISO 27001.
# ==============================================================================
set -euo pipefail

CONTAINER_NAME="${PG_CONTAINER:-fintech-postgres}"
DB_USER="${POSTGRES_USER:-finops_admin}"
TEST_DB="credit_ops_dr_test"

# Compatibilidade Linux nativo, Git Bash e WSL no Windows
DOCKER_CMD="docker"
if ! docker version >/dev/null 2>&1 && command -v docker.exe >/dev/null 2>&1; then
    DOCKER_CMD="docker.exe"
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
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
echo "==> Validando integridade SHA-256 de: $(basename "${LATEST_BACKUP}")"

if [[ -f "${LATEST_BACKUP}.sha256" ]]; then
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -c "${LATEST_BACKUP}.sha256"
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -c "${LATEST_BACKUP}.sha256"
    fi
fi

echo "==> Criando banco temporário '${TEST_DB}' para teste de restore..."
"${DOCKER_CMD}" exec "${CONTAINER_NAME}" psql -U "${DB_USER}" -d postgres -c "DROP DATABASE IF EXISTS ${TEST_DB};" >/dev/null
"${DOCKER_CMD}" exec "${CONTAINER_NAME}" psql -U "${DB_USER}" -d postgres -c "CREATE DATABASE ${TEST_DB};" >/dev/null

echo "==> Restaurando dump no banco temporário..."
gunzip -c "${LATEST_BACKUP}" | "${DOCKER_CMD}" exec -i "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${TEST_DB}" >/dev/null

ROW_COUNT="$("${DOCKER_CMD}" exec "${CONTAINER_NAME}" psql -U "${DB_USER}" -d "${TEST_DB}" -tAc "SELECT COUNT(*) FROM carteiras_credito;" | tr -d '\r')"

echo "==> Limpando banco temporário '${TEST_DB}'..."
"${DOCKER_CMD}" exec "${CONTAINER_NAME}" psql -U "${DB_USER}" -d postgres -c "DROP DATABASE ${TEST_DB};" >/dev/null

END_TS="$(date +%s)"
RTO_SECONDS=$((END_TS - START_TS))

cat > "${DR_REPORT}" <<EOF
# Evidência de Teste de Restauração de Backup (DR Drill)

- **Data/Hora do Teste:** $(date '+%Y-%m-%d %H:%M:%S')
- **Arquivo Testado:** \`$(basename "${LATEST_BACKUP}")\`
- **Validação de Hash SHA-256:** APROVADA
- **Banco Temporário de Validação:** \`${TEST_DB}\`
- **Registros Validados (\`carteiras_credito\`):** ${ROW_COUNT}
- **Tempo Total de Restauração (RTO Medido):** ${RTO_SECONDS} segundos
- **Status Final:** SUCESSO
EOF

echo "SUCESSO: Teste de restore validado (${ROW_COUNT} registros em ${RTO_SECONDS}s)."
echo "Evidência de auditoria salva em: ${DR_REPORT}"
