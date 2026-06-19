# PROD Replica Notes

## QA facts discovered from bastion

- Bastion: `ubuntu@13.201.93.182`
- QA cluster: `educrypt-qa-cluster`
- Region: `ap-south-1`
- AWS account: `410477564402`
- Kubernetes version: `1.35`
- Endpoint access: private only
- VPC reused for PROD by current Terraform config: `vpc-3d7c1954`
- Subnets:
  - `subnet-0293da99c24e3dac7`
  - `subnet-0b6ed17b309134179`
  - `subnet-03992fae55793dc74`
- Cluster security group: `sg-0ed19b089ea758e88`
- Secrets encryption: enabled with KMS
- Deletion protection: enabled
- Nodes observed:
  - `educrypt-qa-ng2-small`, `t4g.medium`, `arm64`, `ap-south-1b`
  - `educrypt-qa-ng2`, `c7g.xlarge`, `arm64`, `ap-south-1c`

## QA Helm releases

- `monitoring` in `monitoring`: `kube-prometheus-stack-83.4.2`
- `loki` in `monitoring`: `loki-stack-2.10.3`
- `promtail` in `monitoring`: `promtail-6.17.1`

## QA manually managed components now represented in Helm

- Application deployments/services/HPAs/ALB ingress: `charts/educrypt-apps`
- AWS Load Balancer Controller: `eks/aws-load-balancer-controller`
- ExternalDNS: `external-dns/external-dns`
- Metrics Server: `metrics-server/metrics-server`

## Required PROD replacements before apply

Replace these placeholders:

- `REPLACE_WITH_PROD_VPC_ID`
- `REPLACE_WITH_PROD_AWS_LOAD_BALANCER_CONTROLLER_IRSA_ROLE_ARN`
- `REPLACE_WITH_PROD_EXTERNAL_DNS_IRSA_ROLE_ARN`
- `REPLACE_WITH_PROD_ACM_CERTIFICATE_ARN`

Also replace QA image repositories/tags in `values/prod.yaml` if PROD images are built into a separate ECR repository.

## Important boundary

Helm can recreate the in-cluster layer. It cannot create the EKS control plane, KMS key, managed nodegroups, IAM OIDC provider, or IRSA roles. This workspace now uses Terraform for those resources while reusing the existing VPC/subnets.
