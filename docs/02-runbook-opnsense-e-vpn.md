# 02 - Runbook: Administração OPNsense e Gestão de Acessos OpenVPN

> **Código do Procedimento:** `SOP-NET-002`  
> **Público-alvo:** Analistas de Infraestrutura e Segurança  
> **Pré-requisito obrigatório:** Chamado aprovado pelo gestor no **Jira** (projeto `INFRA`).

---

## 1. Boas Práticas de Administração no OPNsense

1. **Uso obrigatório de Aliases (`Firewall > Aliases`):** Nunca criar regras com IPs avulsos espalhados. Atualizar os Aliases documentados em `network-security/opnsense/firewall-rules-matrix.csv` (ex.: `ALIAS_VPN_COLABORADORES`, `ALIAS_VPN_PARCEIROS`).
2. **Backup antes de mudanças (`System > Configuration > Backups`):** Sempre baixar o XML criptografado da configuração atual antes de alterar regras críticas, NAT ou atualizar o firmware do OPNsense.
3. **Janela de Atualização:** Updates de versão do OPNsense devem ser aplicados fora do horário comercial, com validação prévia das notas de release e teste imediato dos túneis Site-to-Site e Client-to-Site após reboot.

---

## 2. Concessão de Acesso VPN (Colaborador ou Parceiro)

1. Validar no chamado Jira se há aprovação do gestor da área e data de expiração (obrigatória de até **90 dias** para parceiros).
2. Registrar a operação executando o script de governança:
   ```bash
   bash scripts/bash/openvpn_access_manager.sh grant nome.sobrenome colaborador INFRA-205
   ```
3. No OPNsense:
   - Emitir certificado individual em `System > Trust > Certificates` usando a CA interna da VPN.
   - Criar/vincular o usuário em `System > Access > Users` e gerar a semente **TOTP (MFA)**.
   - Configurar **Client Specific Override (CSO)** se o usuário precisar pertencer a um Alias específico de firewall (ex.: `ALIAS_VPN_PARCEIROS` ou `ALIAS_VPN_INFRA_ADMINS`).
   - Exportar o perfil `.ovpn` em `VPN > OpenVPN > Client Export`.
4. **Comunicação clara com o usuário (Template de resposta no Jira):**
   > *"Olá, [Nome]! Seu acesso à VPN corporativa foi configurado conforme solicitado no chamado. Enviei o arquivo de conexão e o passo a passo ilustrado de instalação do OpenVPN Connect pelo nosso canal seguro. Para ativar o código de verificação em duas etapas (MFA) no celular, me chame rapidamente no Teams para validarmos juntos seu primeiro acesso!"*

---

## 3. Revogação Imediata de Acesso VPN (Offboarding)

> **SLA Crítico:** Executar em até **15 minutos** após acionamento de desligamento pelo RH/Segurança.

1. Registrar a revogação:
   ```bash
   bash scripts/bash/openvpn_access_manager.sh revoke nome.sobrenome colaborador INFRA-310
   ```
2. Em `System > Trust > Revocation`, adicionar o certificado do usuário na **CRL (Certificate Revocation List)** vinculada ao servidor OpenVPN.
3. Em `System > Access > Users`, marcar a conta como **Disabled**.
4. Em `VPN > OpenVPN > Connection Status`, verificar se há túnel ativo do usuário e clicar em **Disconnect / Kill Session**.
5. Salvar captura de tela da CRL e do status da conta desativada como evidência no chamado Jira.
