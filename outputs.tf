# Service do proxy do Kong (release "kong" do chart kong => kong-kong-proxy), lido para expor o hostname do LB
data "kubernetes_service" "kong_proxy" {
  metadata {
    name      = "kong-kong-proxy"
    namespace = module.kong.namespace
  }

  depends_on = [module.kong]
}

output "ecr_repository_urls" {
  description = "URL do repositório ECR de cada microsserviço (mapa serviço => URL)"
  value       = { for svc, m in module.ecr : svc => m.repository_url }
}

output "kong_proxy_hostname" {
  description = "Hostname do Load Balancer do Kong (entrada das APIs e do webhook do Mercado Pago)"
  value       = try(data.kubernetes_service.kong_proxy.status[0].load_balancer[0].ingress[0].hostname, null)
}

output "eks_cluster_name" {
  description = "Nome do Cluster EKS"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Endpoint do Cluster EKS"
  value       = module.eks.cluster_endpoint
}

output "kong_namespace" {
  description = "Namespace onde o Kong (API Gateway) foi instalado"
  value       = module.kong.namespace
}

output "homolog_namespace" {
  description = "Namespace de homologação (deploy da aplicação principal)"
  value       = kubernetes_namespace.homolog.metadata[0].name
}

output "prod_namespace" {
  description = "Namespace de produção (deploy da aplicação principal)"
  value       = kubernetes_namespace.prod.metadata[0].name
}

output "newrelic_namespace" {
  description = "Namespace do New Relic, se instalado (vazio quando new_relic_license_key não estiver configurada)"
  value       = try(module.newrelic[0].namespace, null)
}

output "customer_jwt_kong_plugin_name" {
  description = "Nome do KongClusterPlugin de validação do JWT de cliente (ADR-006) - referenciar via anotação konghq.com/plugins no Ingress das rotas públicas"
  value       = "customer-jwt-auth"
}

output "terraform_lock_table_name" {
  description = "Nome da tabela DynamoDB de lock do state (usar em backends.tf apos a Fase 1 aplicar, ver dynamodb.tf)"
  value       = aws_dynamodb_table.terraform_lock.name
}

output "vpc_id" {
  description = "ID da VPC default usada pelo cluster (consumido via terraform_remote_state pela pasta infra/ dos microsserviços)"
  value       = data.aws_vpc.default.id
}

output "subnet_ids" {
  description = "IDs das subnets usadas pelo cluster EKS (consumido via terraform_remote_state pela pasta infra/ dos microsserviços)"
  value       = data.aws_subnets.default.ids
}

output "eks_cluster_security_group_id" {
  description = "Security Group do cluster EKS - usado pelos microsserviços para liberar acesso ao RDS só a partir do cluster"
  value       = module.eks.cluster_security_group_id
}
