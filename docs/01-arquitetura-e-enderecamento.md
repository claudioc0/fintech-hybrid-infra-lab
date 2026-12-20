# 01 - Arquitetura de Rede, Endereçamento IP, VLANs, DNS e NAT

## 1. Visão Geral da Topologia Híbrida

O ambiente foi desenhado para integrar o **Data Center Privado / On-Premises (`10.10.0.0/16`)** à nuvem **Microsoft Azure (`10.20.0.0/16`)**, evitando sobreposição de blocos CIDR (*IP Overlapping*) para viabilizar roteamento limpo via túnel **VPN Site-to-Site (IPsec)** entre o **OPNsense** e o **Azure Virtual Network Gateway**.

---

## 2. Plano de Sub-redes e VLANs

| Ambiente | VLAN | Sub-rede (CIDR) | Gateway | Finalidade / Isolamento | DHCP / IP Estático |
| :--- | :---: | :--- | :--- | :--- | :--- |
| **On-Prem DMZ** | VLAN 10 | `10.10.10.0/24` | `10.10.10.1` | Reverse Proxy / API de Parceiros homologados | Estático |
| **On-Prem Servidores** | VLAN 20 | `10.10.20.0/24` | `10.10.20.1` | Windows Server (AD/DNS interno) e Apps Linux | Estático |
| **On-Prem Dados** | VLAN 30 | `10.10.30.0/24` | `10.10.30.1` | Host Docker PostgreSQL + Monitoramento (Sem acesso direto à Internet) | Estático |
| **Pool OpenVPN Colab.** | Tun0 | `10.10.90.0/24` | `10.10.90.1` | Colaboradores autenticados via Client-to-Site | Pool VPN + CSO |
| **Pool OpenVPN Parceiros**| Tun1 | `10.10.95.0/24` | `10.10.95.1` | Parceiros externos com acesso restrito à VLAN 10 | CSO (IP Fixo por CN) |
| **Azure App Subnet** | N/A | `10.20.10.0/24` | Azure VNet | Workloads Linux migrados para nuvem | Reserva VNet |
| **Azure Data Subnet** | N/A | `10.20.20.0/24` | Azure VNet | Bancos e serviços privados na nuvem | Reserva VNet |

Os admins de Infra recebem IP fixo (CSO) em `10.10.90.0/27`, dentro do pool de colaboradores. Só essa faixa tem SSH liberado no NSG do Azure.

---

## 3. Serviços Essenciais de Rede

### DNS Interno (Split-Horizon)
- **Resolução Interna:** O Windows Server (AD DNS) e o Unbound DNS do OPNsense resolvem o domínio interno `corp.fintech-exemplo.local` apenas para clientes internos e conectados na VPN, nunca expondo registros internos em servidores DNS públicos.
- **Encaminhamento condicional (Conditional Forwarding):** Consultas para recursos privados no Azure são encaminhadas pelo túnel Site-to-Site.

### NAT (Outbound NAT e Port Forwarding)
- **Outbound NAT (SNAT):** Servidores das VLANs internas saem para a internet mascarados pelo IP público da interface WAN do OPNsense apenas nas portas estritamente liberadas (ex.: `TCP/443` para repositórios de patches e upload de backup ao Azure Blob).
- **Port Forwarding (DNAT):** Evitado ao máximo. Nenhum servidor SSH (`22`), RDP (`3389`) ou Banco (`5432`) possui redirecionamento de porta pública. Todo acesso administrativo exige conexão prévia via **OpenVPN + MFA**.

### Roteamento
> Desenho planejado: o Gateway, o túnel IPsec e as rotas ainda não estão no Terraform.

- Rotas estáticas / BGP no túnel IPsec anunciam `10.20.0.0/16` para o lado On-Premises e `10.10.0.0/16` para a tabela de rotas (UDR) das sub-redes no Azure.
