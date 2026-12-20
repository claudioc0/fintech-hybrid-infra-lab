<#
.SYNOPSIS
    Automação de Onboarding e Offboarding de contas no Microsoft Entra ID / Microsoft 365.
.DESCRIPTION
    Demonstra boas práticas de Gestão de Identidades e Acessos (IAM) usando Microsoft Graph PowerShell:
    - Exige número de chamado Jira para rastreabilidade
    - Criação padronizada ou bloqueio imediato no desligamento (revogação de sessões e tokens MFA/OAuth)
    - Roda em simulação por padrão; só altera o tenant com o parâmetro -ExecuteAgainstLiveTenant.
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

$Mode = if ($ExecuteAgainstLiveTenant) { "TENANT" } else { "SIMULACAO" }

function Write-AuditLog {
    param([string]$Message)
    $Entry = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] [$Mode] [Jira:$JiraTicket] $Message"
    Add-Content -Path $AuditLog -Value $Entry -Encoding UTF8
    Write-Host $Entry
}

# Na simulação o passo é registrado como não executado; no tenant, só após a chamada ter sucesso.
function Invoke-Step {
    param([string]$Description, [scriptblock]$Operation)
    if (-not $ExecuteAgainstLiveTenant) {
        Write-AuditLog "NAO EXECUTADO: $Description"
        return
    }
    try {
        & $Operation
    } catch {
        Write-AuditLog "FALHA: $Description | $($_.Exception.Message)"
        throw
    }
    Write-AuditLog "EXECUTADO: $Description"
}

if (-not $ExecuteAgainstLiveTenant) {
    Write-Host "=== MODO SIMULAÇÃO (DRY-RUN) ATIVO ===" -ForegroundColor Yellow
} else {
    # Requer o módulo Microsoft.Graph
    Connect-MgGraph -Scopes "User.ReadWrite.All", "GroupMember.ReadWrite.All", "Group.Read.All" | Out-Null
}

if ($Action -eq "Onboard") {
    Write-AuditLog "INÍCIO ONBOARDING Entra ID para '$UserPrincipalName' ($DisplayName) | Grupo: $DepartmentGroup"

    Invoke-Step "Criar conta com troca de senha obrigatória no primeiro login" {
        $TempPassword = "Tmp!" + [guid]::NewGuid().ToString("N").Substring(0, 16)
        $script:NewUser = New-MgUser -DisplayName $DisplayName -UserPrincipalName $UserPrincipalName `
            -MailNickname $UserPrincipalName.Split("@")[0] -AccountEnabled `
            -PasswordProfile @{ Password = $TempPassword; ForceChangePasswordNextSignIn = $true }
        # A senha aparece uma única vez no console e nunca vai para o log
        Write-Host "Senha temporária (enviar por canal seguro): $TempPassword" -ForegroundColor Cyan
    }

    Invoke-Step "Adicionar ao grupo '$DepartmentGroup' (licença M365 por grupo e Acesso Condicional com MFA configurados no tenant)" {
        $Group = @(Get-MgGroup -Filter "displayName eq '$($DepartmentGroup.Replace("'", "''"))'")
        if ($Group.Count -ne 1) { throw "Esperado 1 grupo '$DepartmentGroup', encontrado(s) $($Group.Count)." }
        New-MgGroupMember -GroupId $Group[0].Id -DirectoryObjectId $script:NewUser.Id
    }

    Write-AuditLog "FIM DO ONBOARDING."
}
elseif ($Action -eq "Offboard") {
    Write-AuditLog "INÍCIO OFFBOARDING (DESLIGAMENTO) Entra ID para '$UserPrincipalName'"

    Invoke-Step "Bloquear login (AccountEnabled = False)" {
        Update-MgUser -UserId $UserPrincipalName -AccountEnabled:$false
    }
    Invoke-Step "Revogar sessões e tokens (Revoke-MgUserSignInSession)" {
        Revoke-MgUserSignInSession -UserId $UserPrincipalName | Out-Null
    }

    Write-AuditLog "PENDENTE (manual): remover grupos, converter a caixa em Shared Mailbox se o gestor pedir e liberar a licença M365."
    Write-AuditLog "PENDENTE (manual): revogar o certificado OpenVPN no OPNsense."
    Write-AuditLog "FIM DO OFFBOARDING."
}
