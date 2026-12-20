<#
.SYNOPSIS
    Coleta evidências de segurança, patches, serviços críticos e administradores locais em Windows Server / Windows.
.DESCRIPTION
    Gera um relatório Markdown pronto para anexar em auditorias internas, revisões mensais de infraestrutura
    ou chamados no Jira. Não altera configurações do sistema (somente leitura).
#>
[CmdletBinding()]
param(
    [string]$OutputDirectory = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
    $ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    $OutputDirectory = Join-Path $ScriptDir "..\..\reports"
}

if (-not (Test-Path -Path $OutputDirectory)) {
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$ReportPath = Join-Path $OutputDirectory "windows_audit_$Timestamp.md"

$OsInfo = Get-CimInstance -ClassName Win32_OperatingSystem
$ComputerName = $env:COMPUTERNAME

# 1. Status dos Perfis de Firewall do Windows
try {
    $FirewallProfiles = Get-NetFirewallProfile | Select-Object Name, Enabled
} catch {
    $FirewallProfiles = @()
}

# 2. Últimos 5 Patches / Hotfixes instalados
try {
    $RecentHotfixes = Get-HotFix | Sort-Object InstalledOn -Descending -ErrorAction SilentlyContinue | Select-Object -First 5 HotFixID, Description, InstalledOn
} catch {
    $RecentHotfixes = @()
}

# 3. Membros do Grupo Administradores Locais (Controle de Acesso Privilegiado - CIS / ISO 27001)
try {
    $LocalAdmins = Get-LocalGroupMember -Group "Administrators" -ErrorAction Stop | Select-Object Name, PrincipalSource, ObjectClass
} catch {
    try {
        $LocalAdmins = Get-LocalGroupMember -Group "Administradores" -ErrorAction Stop | Select-Object Name, PrincipalSource, ObjectClass
    } catch {
        $LocalAdmins = @()
    }
}

# 4. Serviços Críticos do Sistema
$TargetServices = @("EventLog", "WinDefend", "wuauserv", "LanmanServer", "Dnscache")
$ServicesStatus = Get-Service -Name $TargetServices -ErrorAction SilentlyContinue | Select-Object Name, DisplayName, Status, StartType

# 5. Espaço em Disco
$Disks = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3" | Select-Object DeviceID,
    @{Name="Total_GB";Expression={[math]::Round($_.Size / 1GB, 2)}},
    @{Name="Livre_GB";Expression={[math]::Round($_.FreeSpace / 1GB, 2)}},
    @{Name="Livre_Pct";Expression={[math]::Round(($_.FreeSpace / $_.Size) * 100, 1)}}

# Montagem do Relatório em Markdown
$Lines = @()
$Lines += "# Relatorio de Auditoria e Saude - Windows"
$Lines += ""
$Lines += "- **Host:** ``$ComputerName``"
$Lines += "- **Sistema Operacional:** $($OsInfo.Caption) (Build $($OsInfo.BuildNumber))"
$Lines += "- **Ultimo Boot:** $($OsInfo.LastBootUpTime)"
$Lines += "- **Data da Coleta:** $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
$Lines += ""
$Lines += "## 1. Perfis de Firewall"
foreach ($fw in $FirewallProfiles) {
    $Lines += "- **$($fw.Name):** Enabled = ``$($fw.Enabled)``"
}
$Lines += ""
$Lines += "## 2. Administradores Locais (Revisao de Privilegios)"
if ($LocalAdmins.Count -gt 0) {
    foreach ($adm in $LocalAdmins) {
        $Lines += "- ``$($adm.Name)`` ($($adm.ObjectClass) - Origem: $($adm.PrincipalSource))"
    }
} else {
    $Lines += "- *(Nao foi possivel enumerar sem privilegio elevado ou grupo localizado)*"
}
$Lines += ""
$Lines += "## 3. Ultimos Patches / Hotfixes Instalados"
foreach ($hf in $RecentHotfixes) {
    $Lines += "- **$($hf.HotFixID)** ($($hf.Description)) - Instalado em: $($hf.InstalledOn)"
}
$Lines += ""
$Lines += "## 4. Servicos Criticos"
foreach ($svc in $ServicesStatus) {
    $Lines += "- **$($svc.Name)** ($($svc.DisplayName)): ``$($svc.Status)`` (Inicializacao: $($svc.StartType))"
}
$Lines += ""
$Lines += "## 5. Capacidade de Disco"
foreach ($d in $Disks) {
    $Lines += "- **Unidade $($d.DeviceID)** Livre: $($d.Livre_GB) GB de $($d.Total_GB) GB ($($d.Livre_Pct)%)"
}

$Lines | Set-Content -Path $ReportPath -Encoding UTF8
Write-Host "Relatório de auditoria Windows gerado com sucesso em: $ReportPath" -ForegroundColor Green
