#!/usr/bin/env bash
# ==============================================================================
# Script: pg_backup_offsite.sh
# Objetivo: Realiza backup lógico do PostgreSQL (Docker), gera hash SHA-256 para
#           evidência de integridade, aplica retenção local e envia opcionalmente
#           ao Azure Blob Storage.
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
DB_NAME="${POSTGRES_DB:-credit_ops_db}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-7}"

BACKUP_DIR="${ROOT_DIR}/backups"
REPORT_DIR="${ROOT_DIR}/reports"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_FILE="${BACKUP_DIR}/${DB_NAME}_${TIMESTAMP}.sql.gz"
LOG_FILE="${REPORT_DIR}/backup_execution.log"

mkdir -p "${BACKUP_DIR}" "${REPORT_DIR}"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "${LOG_FILE}"
}

log "INFO: Iniciando rotina de backup do banco '${DB_NAME}' no container '${CONTAINER_NAME}'..."

if ! "${DOCKER_CMD}" ps --format '{{.Names}}' | tr -d '\r' | grep -q "^${CONTAINER_NAME}$"; then
    log "ERRO: Container '${CONTAINER_NAME}' não está em execução."
    exit 1
fi

# Grava em arquivo .partial e só renomeia se o dump terminar sem erro,
# para que um backup incompleto nunca seja tratado como válido.
PARTIAL_FILE="${BACKUP_FILE}.partial"
trap 'rm -f "${PARTIAL_FILE}"' EXIT

if ! "${DOCKER_CMD}" exec "${CONTAINER_NAME}" pg_dump -U "${DB_USER}" -d "${DB_NAME}" --clean --if-exists | gzip -9 > "${PARTIAL_FILE}"; then
    log "ERRO: pg_dump falhou. Nenhum backup foi gerado."
    exit 1
fi
mv "${PARTIAL_FILE}" "${BACKUP_FILE}"

# Hash SHA-256 com nome relativo, para a conferência funcionar mesmo se o arquivo for movido
echo "$(sha256_of "${BACKUP_FILE}")  $(basename "${BACKUP_FILE}")" > "${BACKUP_FILE}.sha256"

FILE_SIZE="$(du -h "${BACKUP_FILE}" | cut -f1)"
log "SUCESSO: Backup gerado em '${BACKUP_FILE}' (${FILE_SIZE}) com hash SHA-256."

# Envio Off-site opcional para Azure Blob Storage (caso variáveis estejam configuradas)
if [[ -n "${AZURE_STORAGE_ACCOUNT:-}" && -n "${AZURE_STORAGE_CONTAINER:-}" ]]; then
    if command -v az >/dev/null 2>&1; then
        log "INFO: Enviando backup e hash via HTTPS para Azure Blob Storage (${AZURE_STORAGE_ACCOUNT})..."
        for artifact in "${BACKUP_FILE}" "${BACKUP_FILE}.sha256"; do
            az storage blob upload \
                --account-name "${AZURE_STORAGE_ACCOUNT}" \
                --container-name "${AZURE_STORAGE_CONTAINER}" \
                --file "${artifact}" \
                --name "$(basename "${artifact}")" \
                --auth-mode login \
                --only-show-errors
        done
        log "SUCESSO: Upload off-site concluído no Azure."
    else
        log "AVISO: Azure CLI não encontrada; mantendo apenas cópia local."
    fi
fi

# Rotação de retenção local
log "INFO: Removendo backups locais com mais de ${RETENTION_DAYS} dias..."
find "${BACKUP_DIR}" -type f -name "*.sql.gz*" -mtime +"${RETENTION_DAYS}" -delete

log "INFO: Rotina de backup finalizada com sucesso."
