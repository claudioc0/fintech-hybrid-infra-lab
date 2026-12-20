#!/usr/bin/env bash
# ==============================================================================
# Script: linux_hardening_audit.sh
# Objetivo: Auditoria não-destrutiva de segurança em servidores Linux baseada
#           em boas práticas CIS Benchmarks (SSH, permissões, usuários, firewall).
# ==============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REPORT_DIR="${ROOT_DIR}/reports"
mkdir -p "${REPORT_DIR}"
REPORT_FILE="${REPORT_DIR}/linux_hardening_audit_$(date +%Y%m%d).txt"

{
    echo "================================================================"
    echo " RELATÓRIO DE AUDITORIA DE HARDENING LINUX (BASE CIS BENCHMARK)"
    echo " Host: $(hostname) | Data: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "================================================================"
    echo ""

    echo "[1] CONTAS COM UID 0 (Apenas 'root' deve aparecer):"
    awk -F: '($3 == 0) { print " - " $1 }' /etc/passwd || true
    echo ""

    echo "[2] CONFIGURAÇÃO CRÍTICA DO SSH (/etc/ssh/sshd_config):"
    if [[ -r /etc/ssh/sshd_config ]]; then
        grep -E "^(PermitRootLogin|PasswordAuthentication|PubkeyAuthentication|MaxAuthTries)" /etc/ssh/sshd_config || echo " - Usando padrões do sistema (recomenda-se explicitar PermitRootLogin no e PasswordAuthentication no)"
    else
        echo " - Arquivo /etc/ssh/sshd_config não encontrado ou sem permissão de leitura."
    fi
    echo ""

    echo "[3] PERMISSÕES DE ARQUIVOS SENSÍVEIS:"
    for file in /etc/passwd /etc/shadow /etc/sudoers; do
        if [[ -e "$file" ]]; then
            ls -l "$file"
        fi
    done
    echo ""

    echo "[4] STATUS DE FIREWALL LOCAL (UFW / NFTABLES):"
    if command -v ufw >/dev/null 2>&1; then
        ufw status || true
    elif command -v nft >/dev/null 2>&1; then
        nft list ruleset | head -n 20 || true
    else
        echo " - Nenhum gerenciador UFW/nftables detectado neste ambiente."
    fi
    echo ""

    echo "[5] USO DE DISCO E MEMÓRIA:"
    df -h /
    free -h 2>/dev/null || true

} | tee "${REPORT_FILE}"

echo ""
echo "Relatório salvo em: ${REPORT_FILE}"
