#!/usr/bin/env bash
# Funções compartilhadas pelos scripts de backup e restore.

# Lê de docker-stack/.env apenas as chaves usadas pelos scripts, sem executar o arquivo.
# Variáveis já definidas no ambiente têm precedência.
load_env() {
    local env_file="$1" key value
    [[ -f "${env_file}" ]] || return 0
    while IFS='=' read -r key value || [[ -n "${key}" ]]; do
        value="${value%$'\r'}"
        case "${key}" in
            POSTGRES_USER|POSTGRES_DB|BACKUP_RETENTION_DAYS)
                [[ -n "${!key:-}" ]] || export "${key}=${value}"
                ;;
        esac
    done < "${env_file}"
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum < "$1" | awk '{print $1}'
    else
        shasum -a 256 < "$1" | awk '{print $1}'
    fi
}
