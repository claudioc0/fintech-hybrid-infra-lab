# Relatório de incidente simulado: PostgreSQL indisponível

- **Data:** 2026-12-20 (horários em America/Sao_Paulo; logs dos containers em UTC)
- **Ambiente:** lab local em Docker Desktop, com dados sintéticos
- **Natureza:** falha provocada de propósito para exercitar o playbook `INC-DB-01`
- **Execução:** injeção da falha, coleta do diagnóstico e correção automatizadas por script
- **Severidade do alerta:** critical

## Linha do tempo

| Horário | Evento |
| :--- | :--- |
| 10:58:08 | Estado inicial: nenhum alerta ativo |
| 10:58:09 | Falha injetada: docker stop fintech-postgres |
| 10:58:39 | Prometheus detectou: PostgreSQLDown pendente |
| 10:59:39 | Alerta PostgreSQLDown disparando |
| 10:59:52 | Notificação recebida pelo webhook |
| 10:59:52 | Diagnóstico coletado (playbook INC-DB-01) |
| 10:59:56 | Telas capturadas |
| 10:59:56 | Correção: docker start fintech-postgres |
| 10:59:57 | pg_isready: accepting connections |
| 11:00:09 | Alerta encerrado no Prometheus |
| 11:00:51 | Notificação de resolvido recebida |

## Diagnóstico

O container estava `Exited (0)`, sem `OOMKilled`, e o log mostra `received fast shutdown request`. Foi uma parada ordenada, e não queda por falta de memória ou corrupção. A política `restart: unless-stopped` não religa um container parado manualmente, por isso foi preciso iniciá-lo.

## Evidências

![Dashboard com o banco fora](grafana-banco-fora.png)

![Alerta disparando no Prometheus](prometheus-alerta.png)

![Dashboard após a recuperação](grafana-recuperado.png)

```text
$ docker ps -a --filter name=fintech-postgres --format "{{.Names}}: {{.Status}}"
fintech-postgres: Exited (0) About a minute ago

$ docker inspect fintech-postgres --format "OOMKilled={{.State.OOMKilled}} ExitCode={{.State.ExitCode}}"
OOMKilled=false ExitCode=0

$ docker logs --tail 8 fintech-postgres
2026-12-20 13:58:08.763 UTC [1] LOG:  received fast shutdown request
2026-12-20 13:58:08.767 UTC [1] LOG:  aborting any active transactions
2026-12-20 13:58:08.767 UTC [71] FATAL:  terminating connection due to administrator command
2026-12-20 13:58:08.771 UTC [1] LOG:  background worker "logical replication launcher" (PID 62) exited with exit code 1
2026-12-20 13:58:08.773 UTC [57] LOG:  shutting down
2026-12-20 13:58:08.776 UTC [57] LOG:  checkpoint starting: shutdown immediate
2026-12-20 13:58:08.794 UTC [57] LOG:  checkpoint complete: wrote 0 buffers (0.0%); 0 WAL file(s) added, 0 removed, 0 recycled; write=0.001 s, sync=0.001 s, total=0.021 s; sync files=0, longest=0.000 s, average=0.000 s; distance=0 kB, estimate=3574 kB; lsn=0/225ADD8, redo lsn=0/225ADD8
2026-12-20 13:58:08.804 UTC [1] LOG:  database system is shut down

$ docker logs fintech-alert-sink
FIRING   PostgreSQLDown severity=critical inicio=2026-12-20T13:59:38.981Z fim=0001-01-01T00:00:00Z
RESOLVED PostgreSQLDown severity=critical inicio=2026-12-20T13:59:38.981Z fim=2026-12-20T14:00:08.981Z
```

## O que o exercício mostrou

- O alerta disparou cerca de 90 segundos após a falha. O tempo vem do intervalo de coleta (15s) somado ao `for: 1m`, que evita alarme por oscilação curta.
- O dashboard mostrava disco em 100% por causa de uma montagem somente leitura do WSL, o que geraria alerta falso. A regra `DiscoAcima85` passou a ignorar sistemas somente leitura, com teste em `alert_rules.test.yml`.

## Ações pendentes

- Notificar um canal real (Teams ou e-mail). Hoje o destino é um webhook local que só registra em log.
- Monitorar a disponibilidade também do ponto de vista da aplicação.
