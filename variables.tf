variable "aws_region" {
  description = "Região AWS padrão"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Nome base do projeto"
  type        = string
  default     = "oficina-fase4"
}

variable "services" {
  description = "Microsserviços da Fase 4 - cada um ganha um repositório no ECR (<project_name>-<serviço>)"
  type        = list(string)
  default     = ["os-service", "billing-service", "execution-service"]
}

variable "node_desired_size" {
  description = "Quantidade de nós (t3.medium) do cluster. Fase 4: 3 nós para 3 JVMs por namespace (plano 02)"
  type        = number
  default     = 3
}

variable "environment" {
  description = "Ambiente de execução"
  type        = string
  default     = "lab"
}

variable "customer_jwt_secret" {
  description = "Segredo (HS256) do JWT de cliente - mesmo valor de CUSTOMER_JWT_SECRET em oficina-fase4-auth-function e nos microsserviços. Usado para o Kong validar o token na borda (ADR-006)."
  type        = string
  sensitive   = true
}

variable "customer_jwt_issuer" {
  description = "Claim 'iss' do JWT de cliente - vira o username do KongConsumer. Precisa bater com CUSTOMER_JWT_ISSUER em oficina-fase4-auth-function."
  type        = string
  default     = "customer-app"
}

variable "new_relic_license_key" {
  description = "License Key da conta New Relic. Vazia por padrão - nesse caso o modulo newrelic não é instalado (count = 0)."
  type        = string
  sensitive   = true
  default     = ""
}