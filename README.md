# 🏦 FinTech Hybrid Infra & Security Lab

> **Projeto prático de Infraestrutura Híbrida, Cloud (Azure), Segurança de Rede (OPNsense/OpenVPN), Containers (Docker/PostgreSQL), Observabilidade e Automação Operacional.**

Este repositório simula a operação, o hardening e a documentação de um ambiente híbrido de uma empresa do **setor financeiro / crédito**, com o desenho da conexão entre um ambiente privado (on-premises / provedor dedicado) e a nuvem pública (**Microsoft Azure**), com foco em **disponibilidade, controle de custos, gestão de acessos, conformidade (LGPD / CIS / ISO 27001) e resposta a incidentes**.

---

## ✅ O que está implementado, simulado e planejado

| Situação | Itens |
| :--- | :--- |
| **Implementado** (executável) | Stack Docker com PostgreSQL, exporters, Prometheus, Alertmanager (webhook local) e dashboard no Grafana; [incidente simulado e evidências](docs/evidencias/README.md); backup com hash e teste de restore; auditorias Linux e Windows; Terraform validado com `terraform validate` |
| **Simulado** | Ciclo de vida no Entra ID (dry-run por padrão, modo real não testado em tenant); registro de acessos VPN (as ações no OPNsense são manuais); matriz de firewall e template OpenVPN |
| **Planejado** | OPNsense em VM; VPN site-to-site com Gateway no Azure; regras de NAT; notificação em canal real (Teams ou e-mail); agendamento do backup |

O Terraform ainda não foi aplicado em uma assinatura Azure por este repositório.

---

## 🎯 Objetivos do Projeto

Demonstrar na prática as rotinas essenciais de um **Analista de Infraestrutura e Cloud**:

1. **Cloud & Controle de Custos (Azure + Terraform):** Provisionamento de VNet segmentada, NSGs (menor privilégio), VM Linux, Storage Account para backup externo e **alerta automático de orçamento (FinOps)**.
2. **Perímetro, Firewall e VPN (OPNsense + OpenVPN):** Arquitetura de segmentação em sub-redes/VLANs, regras de firewall com Aliases, NAT e ciclo de vida de acessos VPN (*client-to-site* para colaboradores/parceiros; *site-to-site* com Azure planejado).
3. **Containers, Banco de Dados e Continuidade (Docker + PostgreSQL):** Ambiente containerizado com healthchecks, rede isolada, rotina automatizada de **backup com hash SHA-256** e **teste automatizado de restore (Disaster Recovery Drill)**.
4. **Monitoramento e Resposta a Incidentes (Prometheus + Grafana):** Coleta de métricas do banco e infraestrutura com playbooks de triagem N1/N2 antes do escalonamento.
5. **Administração Linux, Windows Server e Entra ID (Bash + PowerShell):** Scripts de auditoria de hardening (baseado em CIS Benchmarks), verificação de patches/serviços no Windows Server e gestão padronizada de contas/MFA no Microsoft Entra ID (M365).
6. **Governança, Documentação e Auditoria:** Runbooks operacionais padronizados, fluxo de atendimento via chamados (Jira) e geração de evidências para auditoria e LGPD.

---

## 🗺️ Arquitetura do Ambiente Híbrido

```mermaid
flowchart LR
    subgraph Remote["Colaboradores & Parceiros"]
        User["💻 Usuário Remoto<br/>(OpenVPN Client + MFA)"]
    end

    subgraph OnPrem["Provedor Privado / On-Premises (10.10.0.0/16)"]
        FW["🛡️ Firewall OPNsense<br/>NAT / Regras / OpenVPN"]
        WinAD["🪟 Windows Server<br/>AD / Arquivos / Patches"]
        DockerHost["🐧 Ubuntu Server (Docker)<br/>PostgreSQL + Prometheus + Grafana"]
        User -->|"UDP 1194 (TLS)"| FW
        FW -->|"VLAN 20 - Servidores"| WinAD
        FW -->|"VLAN 30 - Dados/Containers"| DockerHost
    end

    subgraph Azure["Microsoft Azure (10.20.0.0/16)"]
        VGW["🔗 VPN Gateway (planejado)"]
        NSG["🔒 NSGs por Sub-rede"]
        AzVM["🐧 VM Ubuntu (App/Workload)"]
        Blob["📦 Azure Blob Storage<br/>(Backups Off-site)"]
        Cost["💰 Azure Budget Alert"]
        VGW --> NSG --> AzVM
    end

    subgraph Identity["Identidade & Governança"]
        Entra["🔐 Microsoft 365 / Entra ID<br/>Contas, Grupos, Licenças e MFA"]
    end

    FW <-.->|"IPsec Site-to-Site (planejado)"| VGW
    DockerHost -->|"HTTPS (Backup Off-site, opcional)"| Blob
    Entra -.->|"SSO / Políticas de Acesso"| Remote
```

---

## 📂 Estrutura do Repositório

```text
fintech-hybrid-infra-lab/
├── docker-stack/                  # Stack local funcional: PostgreSQL + Exporters + Prometheus + Alertmanager + Grafana
│   ├── docker-compose.yml
│   ├── .env.example
│   ├── init-db/                   # Script SQL inicial para simular base transacional
│   ├── prometheus/                # Targets, regras de alerta e testes das regras
│   ├── alertmanager/              # Roteamento e receptor local de notificações
│   └── grafana/                   # Datasource e dashboard provisionados
├── iac/
│   └── azure/                     # Infraestrutura como Código (Terraform) para Azure
│       ├── main.tf                # RG, VNet, Sub-redes, NSGs, VM Linux, Storage e Budget
│       ├── variables.tf
│       └── outputs.tf
├── network-security/
│   └── opnsense/                  # Matriz de regras OPNsense com Aliases e template OpenVPN
│       ├── firewall-rules-matrix.csv
│       └── openvpn-client-template.ovpn.example
├── scripts/
│   ├── bash/                      # Automações Linux, Backup/Restore PostgreSQL, VPN e Hardening
│   │   ├── lib.sh
│   │   ├── pg_backup_offsite.sh
│   │   ├── pg_restore_drill.sh
│   │   ├── linux_hardening_audit.sh
│   │   └── openvpn_access_manager.sh
│   └── powershell/                # Automações Windows Server e Microsoft Entra ID / M365
│       ├── Invoke-WindowsServerAudit.ps1
│       └── Manage-EntraIDLifecycle.ps1
└── docs/                          # Documentação Operacional (Runbooks), Incidentes e Compliance
    ├── 01-arquitetura-e-enderecamento.md
    ├── 02-runbook-opnsense-e-vpn.md
    ├── 03-runbook-backup-e-restore-postgres.md
    ├── 04-playbook-incidentes-n1-n2.md
    ├── 05-compliance-lgpd-cis-evidencias.md
    └── evidencias/                # Incidente simulado, restore e testes de alerta
```

---

## 🚀 Como Executar o Laboratório Localmente

### Pré-requisitos
- **Docker** e **Docker Compose** instalados (para subir o banco e monitoramento)
- **Bash** (Linux, WSL2 ou Git Bash no Windows)
- **PowerShell 5.1+** ou **PowerShell 7+** (para rodar a auditoria Windows)
- **Terraform >= 1.5** *(opcional, para validar ou aplicar a infraestrutura Azure)*

### 1. Subir a stack Docker (PostgreSQL + Prometheus + Grafana)

```bash
cd docker-stack
cp .env.example .env
docker compose up -d
docker compose ps
```

Serviços disponíveis localmente:
- **PostgreSQL:** `localhost:5433` *(mapeado em 5433 no host para não conflitar com instâncias locais na 5432)*
- **Prometheus (Métricas e Alertas):** http://localhost:9090
- **Grafana:** http://localhost:3000, dashboard *Lab > Banco e Host* *(login inicial definido no `.env`)*
- **Alertmanager:** http://localhost:9093 (notificações em `docker logs fintech-alert-sink`)

No Docker Desktop, o `node_exporter` mede a máquina virtual do Docker, e não o Windows.

Para testar as regras de alerta:

```bash
docker exec -w /etc/prometheus fintech-prometheus promtool test rules alert_rules.test.yml
```

### 2. Executar Backup e Teste de Restore (DR Drill)

```bash
# Gerar backup comprimido com hash SHA-256 de integridade
bash scripts/bash/pg_backup_offsite.sh

# Testar restauração em banco temporário de validação (prova de integridade para auditoria)
bash scripts/bash/pg_restore_drill.sh
```

### 3. Gerar Evidência de Auditoria em Windows Server / Workstation

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\powershell\Invoke-WindowsServerAudit.ps1
```

### 4. Validar a Infraestrutura Azure (Terraform)

Com Terraform instalado localmente:
```bash
cd iac/azure
terraform init -backend=false
terraform validate
```

Ou via Docker (sem precisar instalar o Terraform na máquina):
```powershell
cd iac/azure
docker run --rm -v "${PWD}:/workspace" -w /workspace hashicorp/terraform:1.9 init -backend=false
docker run --rm -v "${PWD}:/workspace" -w /workspace hashicorp/terraform:1.9 validate
```

---

## 📚 Documentação Operacional e Governança

Toda mudança em produção deve estar associada a um chamado (Jira) e seguir os procedimentos documentados:

- 📐 [Arquitetura, VLANs, Sub-redes e DNS/NAT](docs/01-arquitetura-e-enderecamento.md)
- 🛡️ [Runbook: Administração OPNsense e Acessos OpenVPN](docs/02-runbook-opnsense-e-vpn.md)
- 💾 [Runbook: Operação, Backup e Restore do PostgreSQL](docs/03-runbook-backup-e-restore-postgres.md)
- 🚨 [Playbook: Atendimento de Alertas e Incidentes N1/N2](docs/04-playbook-incidentes-n1-n2.md)
- 🧾 [Evidências de execução](docs/evidencias/README.md)
- 📋 [Matriz de Controles: LGPD, CIS Controls e Auditoria](docs/05-compliance-lgpd-cis-evidencias.md)
