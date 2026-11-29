# oficina-fase4-infra-k8s

Infraestrutura Kubernetes compartilhada da **Fase 4 do Tech Challenge (12SOAT, POSTECH/FIAP)**, provisionada
com Terraform na AWS: o cluster EKS onde rodam os 3 microsserviços da oficina, o API Gateway (Kong), os
repositórios de imagem (ECR) e a observabilidade do cluster (New Relic).

> Este repositório nasceu como cópia do [`oficina-mvp-infra-iac`](https://github.com/lukebria/oficina-mvp-infra-iac)
> (entrega da Fase 3, que continua intacto) e foi adaptado para microsserviços.

## Propósito e limites

| Fica aqui (compartilhado) | Fica em cada microsserviço (pasta `infra/` do repositório dele) |
|---|---|
| Cluster EKS + node group, namespaces `homolog`/`prod` | Banco próprio: RDS PostgreSQL (OS e Billing) ou DynamoDB (Execution) |
| ECR, um repositório por microsserviço | Filas SQS (com DLQ) e tópicos SNS do serviço |
| Kong (API Gateway) + plugin JWT do cliente | `Ingress` do Kong com as rotas do serviço |
| metrics-server (pré-requisito do HPA) | Deployment, Service, HPA, ConfigMap e Secret |
| New Relic (métricas, eventos e logs do cluster) | Instrumentação OpenTelemetry da aplicação |
| Tabela DynamoDB de lock do state | — |

Cada serviço lê deste repositório, via `terraform_remote_state`, o que precisa: VPC, subnets, security group do
cluster, URLs do ECR e hostname do Kong. **Nenhum serviço acessa o banco de outro.**

## Arquitetura

```mermaid
flowchart LR
  user([Cliente / Admin]) -->|HTTPS| lb[AWS Load Balancer]
  mp([Mercado Pago<br/>webhook]) --> lb
  subgraph eks[EKS oficina-fase4-cluster · 3 × t3.medium]
    lb --> kong[Kong<br/>plugin JWT]
    subgraph ns[namespaces homolog / prod]
      os[os-service]
      billing[billing-service]
      exec[execution-service]
    end
    kong -->|/os| os
    kong -->|/billing| billing
    kong -->|/execution| exec
    ms[metrics-server] -.HPA.-> ns
    nr[New Relic<br/>bundle K8s] -.métricas/logs.-> ns
  end
  ecr[(ECR × 3)] -.imagens.-> ns
  ns -.LabRole via IMDS.-> aws[(SQS · SNS · DynamoDB · RDS<br/>infra de cada serviço)]
  nr --> nrc[(New Relic One)]
```

## Tecnologias

- **Terraform** ≥ 1.5 (providers `aws` ~> 5, `kubernetes` ~> 2.30, `helm` ~> 2.13)
- **AWS**: EKS, EC2 (node group com launch template), ECR, DynamoDB (lock), S3 (state)
- **Helm**: Kong, metrics-server, New Relic `nri-bundle`
- **GitHub Actions** para CI/CD

## Estrutura

```
main.tf               chamada dos módulos + tags comuns (Project = oficina-fase4)
variables.tf          project_name, services, node_desired_size, segredos (JWT, New Relic)
outputs.tf            ecr_repository_urls, kong_proxy_hostname, vpc_id, subnet_ids, SG do cluster...
backends.tf           state em S3: bucket oficina-mvp-tfstate-<conta>, key oficina-fase4/infra-k8s/...
namespaces.tf         homolog e prod
kong-jwt-auth.tf      KongConsumer + credential + KongClusterPlugin "customer-jwt-auth"
dynamodb.tf           tabela de lock do state
modules/{eks,ecr,kong,metrics-server,newrelic}
scripts/state-bucket.sh   calcula (e cria, com --create) o bucket de state da conta das credenciais
runbook/              herdado da Fase 3; será adaptado no plano 11
```

## Principais outputs

| Output | Uso |
|---|---|
| `ecr_repository_urls` | Mapa `serviço => URL` usado pelo pipeline de cada microsserviço para enviar a imagem |
| `kong_proxy_hostname` | Entrada das APIs (Swagger, Postman) e URL do webhook do Mercado Pago |
| `vpc_id`, `subnet_ids`, `eks_cluster_security_group_id` | Rede e security group para o RDS e os endpoints de cada serviço |
| `homolog_namespace`, `prod_namespace` | Destino do `kubectl apply` de cada serviço |
| `customer_jwt_kong_plugin_name` | Anotação `konghq.com/plugins` nas rotas do cliente |

## Decisões específicas do ambiente (AWS Academy Learner Lab)

- **Sem IRSA**: o Lab não permite criar IAM roles, então os pods usam a `LabRole` do nó via IMDS. O launch
  template define `http_put_response_hop_limit = 2`; sem isso, os containers não recebem as credenciais.
- **Somente HPA** (sem Cluster Autoscaler) e **namespaces** em vez de clusters por ambiente, para caber no
  crédito do Lab. São decisões herdadas da Fase 3 (ADR-002 e ADR-004).
- **3 nós `t3.medium`**: 3 JVMs por namespace, mais Kong, New Relic e metrics-server.

## CI/CD (`.github/workflows`)

| Workflow | Quando | O que faz |
|---|---|---|
| `create_iac.yml` | PR e push em `homolog`/`master`, ou manual | `fmt` + `validate` (sempre, sem credenciais) → `plan` → `apply` |
| `destroy_iac.yml` | Manual | `terraform destroy` |

**Chave `DEPLOY_ENABLED`** (variable do repositório): com `false` (padrão), PRs e merges só validam. Com `true`,
merges em `homolog`/`master` fazem `plan` e `apply`. O disparo manual (*Run workflow*) sempre aplica.

**Secrets**: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (credenciais temporárias do
Learner Lab, renovadas a cada sessão), `CUSTOMER_JWT_SECRET` (o mesmo da auth-function) e
`NEW_RELIC_LICENSE_KEY`. **Variables**: `DEPLOY_ENABLED` e `AWS_DEFAULT_REGION`.

## Como subir e derrubar

Ordem do ambiente: **este repositório primeiro** (ele cria o bucket de state) → infra e deploy de cada
microsserviço → auth-function.

Pelo GitHub: *Actions → Oficina IaC - Create → Run workflow* (branch `homolog` ou `master`). Para derrubar:
*Oficina IaC - Destroy*. **Derrube sempre no mesmo dia** (custo de cerca de US$ 0,30/h com tudo de pé).

Localmente:

```bash
aws sts get-caller-identity --query Account        # confira a conta do Learner Lab
terraform init -backend-config="bucket=$(bash scripts/state-bucket.sh --create)"
export TF_VAR_customer_jwt_secret=... TF_VAR_new_relic_license_key=...
terraform plan && terraform apply
aws eks update-kubeconfig --name oficina-fase4-cluster --region us-east-1
kubectl get nodes
terraform destroy
```

## Repositórios do projeto (Fase 4)

- [oficina-fase4-os-service](https://github.com/lukebria/oficina-fase4-os-service): OS e orquestrador da Saga
- [oficina-fase4-billing-service](https://github.com/lukebria/oficina-fase4-billing-service): orçamento e pagamento (Mercado Pago)
- [oficina-fase4-execution-service](https://github.com/lukebria/oficina-fase4-execution-service): execução e produção
- [oficina-fase4-auth-function](https://github.com/lukebria/oficina-fase4-auth-function): autenticação por CPF (Lambda)
- **oficina-fase4-infra-k8s**: este repositório

## Fluxo de branches
`feat/*` → `homolog` → `master` (PR obrigatório; `master` e `homolog` protegidas).
