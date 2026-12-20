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

variable "admin_ssh_cidrs" {
  description = "Faixas autorizadas a usar SSH: IPs fixos (CSO) dos admins de Infra na VPN"
  type        = list(string)
  default     = ["10.10.90.0/27"]
}

variable "internal_https_cidrs" {
  description = "Faixas autorizadas a usar HTTPS: servidores on-premises e colaboradores na VPN"
  type        = list(string)
  default     = ["10.10.20.0/24", "10.10.90.0/24"]
}

variable "backup_uploader_object_id" {
  description = "Object ID de quem envia os backups. Se nulo, usa a identidade que executa o Terraform"
  type        = string
  default     = null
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
