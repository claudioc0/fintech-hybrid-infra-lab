variable "project_name" {
  description = "Prefixo padrão para nomenclatura dos recursos no Azure"
  type        = string
  default     = "fintechlab"
}

variable "location" {
  description = "Região do Azure (Brazil South para baixa latência e residência de dados LGPD)"
  type        = string
  default     = "brazilsouth"
}

variable "onprem_cidr" {
  description = "Bloco CIDR da rede privada / VPN OPNsense autorizada a gerenciar recursos"
  type        = string
  default     = "10.10.0.0/16"
}

variable "admin_username" {
  description = "Usuário administrativo da VM Linux"
  type        = string
  default     = "infraadmin"
}

variable "ssh_public_key" {
  description = "Chave pública SSH (ed25519 ou RSA 4096) para acesso sem senha"
  type        = string
  default     = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExemploSubstituaPelaSuaChavePublicaReal infra@fintech"
}

variable "monthly_budget_brl" {
  description = "Orçamento mensal máximo em R$ (ou moeda da assinatura) para alertas de custo"
  type        = number
  default     = 150
}

variable "budget_alert_email" {
  description = "E-mail da equipe de Infraestrutura para receber alertas de orçamento do Azure"
  type        = string
  default     = "infra-alertas@fintech-exemplo.com.br"
}

variable "budget_start_date" {
  description = "Data de início da vigência do orçamento no formato YYYY-MM-01T00:00:00Z"
  type        = string
  default     = "2026-12-01T00:00:00Z"
}
