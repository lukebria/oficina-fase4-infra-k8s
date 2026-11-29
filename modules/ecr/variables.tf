variable "repository_name" {
  description = "Nome do repositório ECR"
  type        = string
}

variable "description" {
  description = "Descrição do repositório (tag Description)"
  type        = string
  default     = "Imagens Docker de microsservico"
}

variable "tags" {
  description = "Tags padrões dos recursos"
  type        = map(string)
  default     = {}
}