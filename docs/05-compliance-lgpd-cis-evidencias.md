# 05 - Matriz de Conformidade: LGPD, CIS Controls v8 e ISO 27001

Em empresas do **setor financeiro e de recuperação de crédito**, a infraestrutura é auditada regularmente por clientes corporativos (bancos/cedentes) e auditorias internas. Abaixo está o mapeamento dos controles implementados neste projeto e as **evidências geradas** para auditoria:

| Controle / Domínio | Referência Normativa | Como este Projeto Implementa | Evidência Gerada para Auditoria |
| :--- | :--- | :--- | :--- |
| **Gestão de Acessos e MFA** | CIS Control 5 & 6 / ISO 27001 A.5.15 / LGPD Art. 46 | OpenVPN com certificado individual + MFA; SSH apenas por chave pública (`disable_password_authentication = true`); scripts exigem ID de chamado Jira. | `reports/vpn_access_audit_log.csv` e `reports/entraid_iam_audit.log` |
| **Revogação Ágil (Offboarding)** | ISO 27001 A.5.18 | Script de desligamento no Entra ID (simulação por padrão) bloqueia login e revoga sessões; a CRL no OPNsense é um passo manual do runbook. | Print da CRL + Log com carimbo de tempo vinculado ao Jira |
| **Segmentação de Rede e Menor Privilégio** | CIS Control 12 / ISO 27001 A.8.22 | Separação em VLANs (DMZ, Servidores, Dados) no OPNsense e NSGs no Azure bloqueando SSH público (`0.0.0.0/0`). | `network-security/opnsense/firewall-rules-matrix.csv` e `iac/azure/main.tf` |
| **Recuperação de Dados e Teste de Backup** | CIS Control 11 / ISO 27001 A.8.13 | Backup com hash `SHA-256` (agendamento via cron documentado), envio HTTPS opcional para Azure Blob privado com *Soft Delete* (14 dias) e script de teste de restore para execução mensal. | `reports/dr_restore_evidence_YYYYMMDD.md` e `reports/backup_execution.log` |
| **Proteção de Dados Pessoais em Testes** | LGPD Art. 6º (Minimização/Prevenção) | Banco do laboratório utiliza dados sintéticos e hash SHA-256 no campo de documento (`documento_hash`), sem expor CPFs reais. | `docker-stack/init-db/01_schema.sql` |
| **Hardening e Gestão de Patches** | CIS Control 4 & 7 / ISO 27001 A.8.8 | Scripts automatizados auditam administradores locais, firewall local, permissões `/etc/shadow`, configuração SSH e últimos Hotfixes instalados. | `reports/windows_audit_*.md` e `reports/linux_hardening_audit_*.txt` |
| **Governança de Custos em Cloud (FinOps)** | Boas práticas CAF Azure | Tags padronizadas em todos os recursos, Storage Lifecycle (Hot -> Cool -> Delete) e Budget Alert em 80% e 100%. | `azurerm_consumption_budget_resource_group` em `iac/azure/main.tf` |
