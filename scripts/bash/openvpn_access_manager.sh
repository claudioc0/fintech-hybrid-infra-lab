#!/usr/bin/env bash
# ==============================================================================
# Script: openvpn_access_manager.sh
# Objetivo: Padroniza e registra evidência auditável de criação e revogação de
#           acessos OpenVPN (colaboradores e parceiros), exigindo número de
#           chamado no Jira antes de qualquer operação.
# Uso:
#   ./openvpn_access_manager.sh grant  <usuario> <colaborador|parceiro> <JIRA-ID>
#   ./openvpn_access_manager.sh revoke <usuario> <colaborador|parceiro> <JIRA-ID>
# ==============================================================================
set -euo pipefail

if [[ $# -lt 4 ]]; then
    echo "Uso: $0 <grant|revoke> <usuario> <colaborador|parceiro> <CHAMADO-JIRA>"
    echo "Exemplo: $0 grant maria.souza colaborador INFRA-204"
    exit 1
fi

ACTION="$1"
VPN_USER="$2"
PROFILE_TYPE="$3"
JIRA_TICKET="$4"

if [[ ! "${JIRA_TICKET}" =~ ^[A-Z]+-[0-9]+$ ]]; then
    echo "ERRO DE GOVERNANÇA: O chamado Jira '${JIRA_TICKET}' é inválido (use formato PROJETO-123)."
    exit 1
fi

if [[ "${PROFILE_TYPE}" != "colaborador" && "${PROFILE_TYPE}" != "parceiro" ]]; then
    echo "ERRO: Perfil deve ser 'colaborador' ou 'parceiro'."
    exit 1
fi

# Restringe o nome para não permitir vírgulas ou quebras de linha no CSV de auditoria
if [[ ! "${VPN_USER}" =~ ^[a-z0-9._-]+$ ]]; then
    echo "ERRO: Usuário deve conter apenas letras minúsculas, números, ponto, hífen ou sublinhado."
    exit 1
fi

if [[ "${ACTION}" != "grant" && "${ACTION}" != "revoke" ]]; then
    echo "ERRO: Ação inválida '${ACTION}'. Use 'grant' ou 'revoke'."
    exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REPORT_DIR="${ROOT_DIR}/reports"
mkdir -p "${REPORT_DIR}"
AUDIT_CSV="${REPORT_DIR}/vpn_access_audit_log.csv"

if [[ ! -f "${AUDIT_CSV}" ]]; then
    echo "Data_Hora,Chamado_Jira,Acao,Usuario,Perfil,Alias_OPNsense,Operador" > "${AUDIT_CSV}"
fi

if [[ "${PROFILE_TYPE}" == "colaborador" ]]; then
    OPNSENSE_ALIAS="ALIAS_VPN_COLABORADORES"
    EXPIRATION_NOTE="Revisão semestral de acessos"
else
    OPNSENSE_ALIAS="ALIAS_VPN_PARCEIROS"
    EXPIRATION_NOTE="Expiração obrigatória em 90 dias (acesso restrito à DMZ)"
fi

# Quem executa o script (nunca o usuário alvo do acesso)
OPERATOR="$(id -un)"
NOW="$(date '+%Y-%m-%d %H:%M:%S')"

case "${ACTION}" in
    grant)
        echo "${NOW},${JIRA_TICKET},GRANT,${VPN_USER},${PROFILE_TYPE},${OPNSENSE_ALIAS},${OPERATOR}" >> "${AUDIT_CSV}"
        cat <<EOF
[VPN ONBOARDING REGISTRADO]
- Chamado Jira : ${JIRA_TICKET}
- Usuário      : ${VPN_USER} (${PROFILE_TYPE})
- Alias Alvo   : ${OPNSENSE_ALIAS}
- Política     : ${EXPIRATION_NOTE}

Próximos passos no OPNsense:
1. System > Trust > Certificates: Emitir certificado cliente '${VPN_USER}' na CA interna.
2. System > Access > Users: Vincular certificado + habilitar TOTP (MFA).
3. Firewall > Aliases: Confirmar IP reservado (CSO) no alias '${OPNSENSE_ALIAS}'.
4. VPN > OpenVPN > Client Export: Exportar arquivo .ovpn e enviar por canal seguro (senha/TOTP por canal separado).
EOF
        ;;
    revoke)
        echo "${NOW},${JIRA_TICKET},REVOKE,${VPN_USER},${PROFILE_TYPE},${OPNSENSE_ALIAS},${OPERATOR}" >> "${AUDIT_CSV}"
        cat <<EOF
[VPN OFFBOARDING / REVOGAÇÃO REGISTRADA]
- Chamado Jira : ${JIRA_TICKET}
- Usuário      : ${VPN_USER} (${PROFILE_TYPE})

Próximos passos imediatos no OPNsense (SLA Desligamento <= 15 min):
1. System > Trust > Revocation (CRL): Adicionar certificado '${VPN_USER}' à lista de revogação da OpenVPN.
2. System > Access > Users: Marcar usuário '${VPN_USER}' como Disabled.
3. VPN > OpenVPN > Connection Status: Encerrar sessão ativa (Kill Client Connection), se houver.
4. Anexar print da CRL atualizada no chamado ${JIRA_TICKET}.
EOF
        ;;
    *)
        echo "ERRO: Ação inválida '${ACTION}'. Use 'grant' ou 'revoke'."
        exit 1
        ;;
esac
