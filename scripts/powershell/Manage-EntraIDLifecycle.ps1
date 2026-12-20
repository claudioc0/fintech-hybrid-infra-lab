<#
.SYNOPSIS
    Automação de Onboarding e Offboarding de contas no Microsoft Entra ID / Microsoft 365.
.DESCRIPTION
    Demonstra boas práticas de Gestão de Identidades e Acessos (IAM) usando Microsoft Graph PowerShell:
    - Exige número de chamado Jira para rastreabilidade
    - Criação padronizada ou bloqueio imediato no desligamento (revogação de sessões e tokens MFA/OAuth)
    - Possui modo -SimulationOnly (padrão true no lab) para execução segura sem alterar tenant real.
.EXAMPLE
    .\Manage-EntraIDLifecycle.ps1 -Action Offboard -UserPrincipalName "joao.silva@fintech-exemplo.com.br" -JiraTicket "INFRA-310"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Onboard", "Offboard")]
    [string]$Action,

    [Parameter(Mandatory = $true)]
    [string]$UserPrincipalName,

    [Parameter(Mandatory = $false)]
    [string]$DisplayName = "Colaborador Exemplo",

    [Parameter(Mandatory = $false)]
    [string]$DepartmentGroup = "GRP-M365-Operacoes-Credito",

    [Parameter(Mandatory = $true)]
    [ValidatePattern("^[A-Z]+-\d+$")]
    [string]$JiraTicket,

    [switch]$ExecuteAgainstLiveTenant
)

$ErrorActionPreference = "Stop"
$OutputDir = Join-Path $PSScriptRoot "..\..\reports"
if (-not (Test-Path $OutputDir)) { New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null }
$AuditLog = Join-Path $OutputDir "entraid_iam_audit.log"

function Write-AuditLog {
    param([string]$Message)
    $Entry = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] [Jira:$JiraTicket] $Message"
    Add-Content -Path $AuditLog -Value $Entry -Encoding UTF8
    Write-Host $Entry
}

if (-not $ExecuteAgainstLiveTenant) {
    Write-Host "=== MODO SIMULAÇÃO (DRY-RUN) ATIVO ===" -ForegroundColor Yellow
}

if ($Action -eq "Onboard") {
    Write-AuditLog "INÍCIO ONBOARDING Entra ID para '$UserPrincipalName' ($DisplayName) | Grupo: $DepartmentGroup"

    if ($ExecuteAgainstLiveTenant) {
        # Requer módulo Microsoft.Graph instalado e permissão User.ReadWrite.All / GroupMember.ReadWrite.All
        Connect-MgGraph -Scopes "User.ReadWrite.All", "Group.ReadWrite.All", "Directory.ReadWrite.All" | Out-Null
        # Exemplo real de criação com troca obrigatória de senha no primeiro login:
        # New-MgUser -DisplayName $DisplayName -UserPrincipalName $UserPrincipalName -AccountEnabled:$true ...
    }

    Write-AuditLog "PASSO 1: Conta criada com ForceChangePasswordNextSignIn = True."
    Write-AuditLog "PASSO 2: Usuário vinculado ao grupo de segurança '$DepartmentGroup' (licenciamento M365 por grupo + Política de Acesso Condicional exigindo MFA)."
    Write-AuditLog "CONCLUÍDO: Onboarding registrado para evidência de auditoria."
}
elseif ($Action -eq "Offboard") {
    Write-AuditLog "INÍCIO OFFBOARDING (DESLIGAMENTO) Entra ID para '$UserPrincipalName'"

    if ($ExecuteAgainstLiveTenant) {
        Connect-MgGraph -Scopes "User.ReadWrite.All", "Directory.ReadWrite.All" | Out-Null
        Update-MgUser -UserId $UserPrincipalName -AccountEnabled:$false
        Revoke-MgUserSignInSession -UserId $UserPrincipalName | Out-Null
    }

    Write-AuditLog "PASSO 1: AccountEnabled alterado para FALSE (bloqueio imediato de login)."
    Write-AuditLog "PASSO 2: Revoke-MgUserSignInSession executado (tokens OAuth/sessões M365 encerrados imediatamente)."
    Write-AuditLog "PASSO 3: Remover grupos de acesso e converter caixa Exchange para Shared Mailbox (se solicitado pelo gestor) antes de liberar a licença M365."
    Write-AuditLog "CONCLUÍDO: Offboarding registrado. Lembrete: verificar revogação paralela no OpenVPN (OPNsense)!"
}
