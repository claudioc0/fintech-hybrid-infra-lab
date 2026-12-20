# 04 - Playbook de Triagem e Resposta a Incidentes (N1 / N2)

> **Princípio Operacional:** Investigar logs, métricas e conectividade básica com autonomia **antes** de escalar para N3 / Coordenador, levando sempre dados objetivos coletados.

---

## Cenário 1: Alerta `PostgreSQLDown` no Prometheus / Grafana (`INC-DB-01`)

### Triagem Autônoma (N1/N2 - Primeiros 5 minutos)
1. **Conferir se o host Linux está acessível via SSH** e se há espaço em disco disponível (`df -h` — disco em 100% é causa comum de parada de banco).
2. **Verificar o estado do container:**
   ```bash
   docker ps -a --filter "name=fintech-postgres"
   docker logs --tail 50 fintech-postgres
   ```
3. **Analisar se é falha apenas no Exporter ou no Banco Real:**
   - Se `pg_isready` responder `accepting connections`, o banco está funcional e apenas o container `fintech-pg-exporter` precisa ser reiniciado (`docker restart fintech-pg-exporter`).
   - Se o container do banco reiniciou por falta de memória (`OOMKilled` em `docker inspect fintech-postgres`), registrar evidência dos logs imediatamente.

### Critério de Escalonamento ao Coordenador
Escalar imediatamente se os logs indicarem **corrupção de bloco/WAL (`PANIC: could not locate a valid checkpoint record`)** ou se o serviço não subir após liberação de espaço/restart controlado. Informar no escalonamento: horário exato do alerta, últimas 20 linhas de log, uso de disco/RAM e impacto percebido pelos usuários.

---

## Cenário 2: Colaborador Não Consegue Conectar na OpenVPN (`INC-VPN-02`)

### Checklist de Diagnóstico Antes de Alterar o Firewall
1. **Testar internet do usuário:** Pedir para acessar um site externo comum ou testar troca temporária para roteador 4G (operadoras domésticas às vezes bloqueiam UDP ou usam CGNAT instável).
2. **Checar relógio do celular/computador:** Desvio de horário maior que 30 segundos invalida o código **TOTP (MFA)**. Orientar sincronização automática de data/hora.
3. **Consultar logs em tempo real no OPNsense (`VPN > OpenVPN > Log File`):**
   - `TLS Error / Certificate revoked`: Certificado vencido ou revogado.
   - `AUTH_FAILED`: Senha incorreta, conta bloqueada no AD/OPNsense ou código MFA digitado junto/separado fora do padrão.
   - *Nenhuma tentativa chegando no log da WAN:* Bloqueio na rede local do colaborador (hotel, coworking ou firewall local do Windows).

### Comunicação Não Técnica com o Usuário
> *"Oi, [Nome]! Verifiquei aqui no servidor da VPN e vi que sua tentativa de login chegou, mas falhou na validação do código temporário do celular. Isso quase sempre acontece quando o horário do celular está alguns segundos adiantado ou atrasado. Você consegue ativar a opção 'Data e hora automáticas' no aparelho e testar novamente comigo na linha?"*

---

## Cenário 3: Disco de Servidor Linux ou Windows Acima de 85% (`INC-SYS-03`)

No lab, o alerta `DiscoAcima85` do Prometheus cobre o host Linux. Servidores Windows ainda não são coletados.

1. **Linux:** Identificar diretórios ofensores sem apagar arquivos de banco manualmente:
   ```bash
   du -xh /var | sort -rh | head -n 15
   journalctl --disk-usage
   docker system df
   ```
   *Ações seguras N1:* Rotacionar logs antigos do systemd (`journalctl --vacuum-time=7d`), limpar imagens Docker órfãs não utilizadas (`docker image prune -f`) e validar se a retenção do `pg_backup_offsite.sh` rodou.
2. **Windows Server:** Executar `Invoke-WindowsServerAudit.ps1`, verificar `C:\Windows\Temp`, logs antigos do IIS (`C:\inetpub\logs\LogFiles`) e acionar Limpeza de Componentes do Windows Update (`Dism.exe /online /Cleanup-Image /StartComponentCleanup`) em janela apropriada.
