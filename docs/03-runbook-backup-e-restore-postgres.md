# 03 - Runbook: Operação, Backup e Restore do PostgreSQL (Docker)

> **Código do Procedimento:** `SOP-DB-003`  
> **RPO (Perda máxima de dados aceitável):** 24 horas (lab) / 1 hora (produção com WAL archiving)  
> **RTO (Tempo máximo de recuperação medido no lab):** < 5 minutos

---

## 1. Verificação Diária de Saúde

Comandos rápidos para checagem operacional do banco containerizado:

```bash
# 1. Verificar status e healthcheck dos containers
docker ps --filter "name=fintech-"

# 2. Testar conectividade direta do motor PostgreSQL
docker exec fintech-postgres pg_isready -U finops_admin -d credit_ops_db

# 3. Inspecionar conexões ativas por estado (idle, active, idle in transaction)
docker exec fintech-postgres psql -U finops_admin -d credit_ops_db \
  -c "SELECT state, count(*) FROM pg_stat_activity GROUP BY state;"
```

---

## 2. Rotina de Backup e Retenção

O script `scripts/bash/pg_backup_offsite.sh` realiza a estratégia **3-2-1 adaptada**:
1. Extrai dump consistente (`pg_dump --clean --if-exists`) sem interromper leituras/escritas.
2. Comprime com `gzip -9` e gera um arquivo `.sha256` ao lado, para detectar corrupção. Se o dump falhar, nenhum arquivo é mantido.
3. Quando `AZURE_STORAGE_ACCOUNT` e `AZURE_STORAGE_CONTAINER` estão definidas, envia o backup e o hash via HTTPS para o container privado `postgresql-offsite-backups` no **Azure Blob Storage** (com *Soft Delete* de 14 dias ativado via Terraform contra exclusão acidental/ransomware).
4. Mantém retenção local limpa (padrão: 7 dias) para evitar esgotamento de disco no servidor Linux.

O agendamento não vem pronto. Exemplo de `crontab` para execução diária às 02h:

```bash
0 2 * * * bash /opt/fintech-lab/scripts/bash/pg_backup_offsite.sh
```

---

## 3. Teste Mensal de Restauração (DR Drill)

> *"Backup sem teste de restore não é backup, é esperança."*

Todo início de mês, o analista deve abrir um chamado preventivo no Jira (`[DR-DRILL] Validação Mensal de Restore PostgreSQL`) e executar:

```bash
bash scripts/bash/pg_restore_drill.sh
```

O script cria automaticamente uma base isolada (`credit_ops_dr_test`), valida o hash SHA-256, restaura os dados, contabiliza os registros da tabela `carteiras_credito`, remove a base temporária e grava o laudo em `reports/dr_restore_evidence_YYYYMMDD.md` para anexar ao Jira e apresentar em auditorias.

---

## 4. Procedimento de Restore Emergencial em Produção

1. Alinhar janela de parada com o Coordenador de Infraestrutura e bloquear tráfego da aplicação para evitar novas escritas.
2. Validar o hash do arquivo desejado:
   ```bash
   (cd backups && sha256sum -c credit_ops_db_<DATA_HORA>.sql.gz.sha256)
   ```
3. Restaurar o banco principal:
   ```bash
   gunzip -c backups/credit_ops_db_<DATA_HORA>.sql.gz | \
     docker exec -i fintech-postgres psql -v ON_ERROR_STOP=1 --single-transaction -U finops_admin -d credit_ops_db
   ```
4. Validar logs, reconectar a aplicação e registrar a linha do tempo no relatório pós-incidente (Post-Mortem).
