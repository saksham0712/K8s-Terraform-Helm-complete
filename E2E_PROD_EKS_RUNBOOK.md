# Educrypt PROD EKS End-to-End Runbook

This document explains what was created for the Educrypt PROD EKS setup, how Terraform and Helm are used, how the private cluster is accessed, and what remains to be completed.

## Architecture Summary

PROD was built as a new EKS cluster in the existing QA VPC/subnets.

Reused AWS networking:

- VPC: `vpc-3d7c1954`
- Subnets:
  - `subnet-0293da99c24e3dac7`
  - `subnet-0b6ed17b309134179`
  - `subnet-03992fae55793dc74`

New PROD resources created by Terraform:

- EKS cluster: `educrypt-prod-cluster`
- Managed node groups
- KMS key for Kubernetes secrets encryption
- IAM/OIDC/IRSA setup
- IRSA role for AWS Load Balancer Controller
- EKS access entry for bastion IAM user
- EKS cluster security group rule allowing the bastion to reach the private Kubernetes API

Installed by Helm:

- AWS Load Balancer Controller
- Metrics Server
- kube-prometheus-stack
- Loki
- Promtail
- Educrypt application services

Skipped for now:

- ExternalDNS, because Route53 hosted zone ARN / ExternalDNS IRSA role is not configured yet.
- App ingress, because the PROD ACM certificate ARN is not configured yet.

## Important Private Cluster Detail

The PROD EKS endpoint is private. This means:

- `aws eks update-kubeconfig` can run from the laptop because it talks to AWS APIs.
- `kubectl` from the laptop fails because the Kubernetes API resolves to a private VPC IP.
- `kubectl` and Helm must run from inside the VPC, currently via the bastion:

```bash
ssh -i ../../educrypt-qa-eks-basion.pem ubuntu@13.201.93.182
cd ~/eks-prod
aws eks update-kubeconfig --region ap-south-1 --name educrypt-prod-cluster
kubectl get nodes
```

## Repository Layout

```text
infra/
  main.tf
  variables.tf
  prod.tfvars
  outputs.tf
  providers.tf
  versions.tf

charts/educrypt-apps/
  Chart.yaml
  values.yaml
  templates/

values/
  aws-load-balancer-controller-prod.yaml
  external-dns-prod.yaml
  loki-prod.yaml
  metrics-server-prod.yaml
  monitoring-prod.yaml
  prod.yaml
  promtail-prod.yaml

scripts/
  render-helm-values.ps1
  install-helm-layer.ps1

out/qa-discovery/
  Read-only QA discovery snapshot
```

## Terraform Layer

Terraform lives in `infra/`.

The stack reuses the existing VPC/subnets and creates the EKS-specific PROD resources.

Main configuration:

- [infra/main.tf](infra/main.tf)
- [infra/prod.tfvars](infra/prod.tfvars)
- [infra/variables.tf](infra/variables.tf)
- [infra/outputs.tf](infra/outputs.tf)

### Current Important Variables

```hcl
aws_region   = "ap-south-1"
cluster_name = "educrypt-prod-cluster"
environment  = "prod"

vpc_id = "vpc-3d7c1954"

private_subnet_ids = [
  "subnet-0293da99c24e3dac7",
  "subnet-0b6ed17b309134179",
  "subnet-03992fae55793dc74"
]

cluster_admin_principal_arns = [
  "arn:aws:iam::410477564402:user/eks-bastion"
]

cluster_endpoint_allowed_cidrs = [
  "172.31.1.159/32"
]
```

`172.31.1.159` is the bastion private IP. This is required because the EKS endpoint is private.

### Terraform Commands

Run from local laptop:

```powershell
cd C:\Users\APP_ADMIN\Downloads\eks\infra
terraform init
terraform plan -var-file prod.tfvars
terraform apply -var-file prod.tfvars
terraform output
```

Validation command:

```powershell
terraform validate
```

### Terraform Outputs Used by Helm

Terraform output included:

```text
cluster_name = educrypt-prod-cluster
vpc_id = vpc-3d7c1954
aws_load_balancer_controller_role_arn = arn:aws:iam::410477564402:role/educrypt-prod-cluster-aws-load-balancer-controller
```

These were written into:

- [values/aws-load-balancer-controller-prod.yaml](values/aws-load-balancer-controller-prod.yaml)

### Does Terraform Destroy Delete the Shared VPC?

No.

The VPC and subnets are only referenced as input variables:

```hcl
vpc_id             = "vpc-3d7c1954"
private_subnet_ids = [...]
```

Terraform does not manage those resources, so `terraform destroy` will not delete the shared VPC/subnets.

Terraform destroy would delete resources created by this stack, including:

- PROD EKS cluster
- PROD managed node groups
- PROD EKS security groups managed by the EKS module
- KMS key/alias created for the cluster
- IAM policies/roles created by this stack
- EKS access entries created by this stack

## Helm Layer

Helm files live in:

- [helmfile.yaml](helmfile.yaml)
- [charts/educrypt-apps](charts/educrypt-apps)
- [values](values)

Although `helmfile.yaml` exists, the actual install was done with plain Helm from the bastion because Helm is already available there.

### Helm Repositories

On the bastion:

```bash
helm repo add eks https://aws.github.io/eks-charts
helm repo add external-dns https://kubernetes-sigs.github.io/external-dns/
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update
```

### Installed Helm Releases

Current deployed releases:

```text
aws-load-balancer-controller   kube-system   aws-load-balancer-controller-3.4.0
metrics-server                 kube-system   metrics-server-3.13.1
monitoring                     monitoring    kube-prometheus-stack-83.4.2
loki                           monitoring    loki-stack-2.10.3
promtail                       monitoring    promtail-6.17.1
educrypt-apps                  prod          educrypt-apps-0.1.0
```

### Helm Install Commands Used

Run from bastion in `~/eks-prod`:

```bash
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version 3.4.0 \
  -f values/aws-load-balancer-controller-prod.yaml \
  --wait \
  --timeout 10m

helm upgrade --install metrics-server metrics-server/metrics-server \
  --namespace kube-system \
  --version 3.13.1 \
  -f values/metrics-server-prod.yaml \
  --wait \
  --timeout 10m

helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --version 83.4.2 \
  -f values/monitoring-prod.yaml \
  --wait \
  --timeout 15m

helm upgrade --install loki grafana/loki-stack \
  --namespace monitoring \
  --version 2.10.3 \
  -f values/loki-prod.yaml \
  --wait \
  --timeout 10m

helm upgrade --install promtail grafana/promtail \
  --namespace monitoring \
  --version 6.17.1 \
  -f values/promtail-prod.yaml \
  --wait \
  --timeout 10m
```

For the app chart, the namespace was created manually to avoid Helm namespace ownership conflict:

```bash
kubectl create namespace prod --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install educrypt-apps ./charts/educrypt-apps \
  --namespace prod \
  -f values/prod.yaml \
  --set namespace.create=false \
  --set ingress.enabled=false \
  --timeout 10m
```

Ingress was disabled because the PROD ACM cert ARN is not set yet.

## Educrypt App Chart

The app chart is:

- [charts/educrypt-apps](charts/educrypt-apps)

It manages:

- `prod` namespace, optionally
- Deployments
- ClusterIP services
- HPAs
- ALB ingress, optionally

Services included:

- `auth-service`
- `chat-nginx`
- `chat-service`
- `course-service`
- `home-service`
- `payment-service`

Current app images are still QA image tags:

```text
410477564402.dkr.ecr.ap-south-1.amazonaws.com/educrypt-qa/authservice:0343906
410477564402.dkr.ecr.ap-south-1.amazonaws.com/educrypt-qa/chatservice:49dfa55
410477564402.dkr.ecr.ap-south-1.amazonaws.com/educrypt-qa/courseservice:57ca0a3
410477564402.dkr.ecr.ap-south-1.amazonaws.com/educrypt-qa/homeservice:dbb99f8
410477564402.dkr.ecr.ap-south-1.amazonaws.com/educrypt-qa/paymentservice:8ee5038
```

Replace these in [values/prod.yaml](values/prod.yaml) when PROD image repositories/tags are ready.

## Current Runtime Status

Cluster base pods are running:

- `aws-node`
- `kube-proxy`
- `coredns`

Platform pods are running:

- AWS Load Balancer Controller
- Metrics Server
- Prometheus stack
- Loki
- Promtail

App pods observed:

Ready:

- `auth-service`
- `chat-nginx`
- `payment-service`

Running but not ready / needs investigation:

- `chat-service`
- `course-service`
- `home-service`

Recommended debugging:

```bash
kubectl get pods -n prod -o wide
kubectl get events -n prod --sort-by=.lastTimestamp | tail -n 80

kubectl logs -n prod deploy/chat-service --tail=100
kubectl logs -n prod deploy/course-service --tail=100
kubectl logs -n prod deploy/home-service --tail=100

kubectl describe pod -n prod -l app=chat
kubectl describe pod -n prod -l app=course
kubectl describe pod -n prod -l app=home
```

Likely causes:

- Missing environment variables
- Missing Kubernetes secrets/config
- Database/Redis/S3/payment provider connectivity
- Health probe path mismatch
- QA images expecting QA-specific configuration

## Enabling Ingress

Ingress is currently disabled for the app chart.

Before enabling it, replace this placeholder in [values/prod.yaml](values/prod.yaml):

```yaml
alb.ingress.kubernetes.io/certificate-arn: REPLACE_WITH_PROD_ACM_CERTIFICATE_ARN
```

Use the real PROD ACM certificate ARN from `ap-south-1`.

Then enable ingress:

```bash
helm upgrade educrypt-apps ./charts/educrypt-apps \
  --namespace prod \
  -f values/prod.yaml \
  --set namespace.create=false \
  --set ingress.enabled=true
```

Check:

```bash
kubectl get ingress -n prod
kubectl describe ingress -n prod educrypt-ingress
kubectl logs -n kube-system deploy/aws-load-balancer-controller --tail=100
```

## Enabling ExternalDNS

ExternalDNS is currently skipped because this is still unset:

```yaml
eks.amazonaws.com/role-arn: REPLACE_WITH_PROD_EXTERNAL_DNS_IRSA_ROLE_ARN
```

To enable ExternalDNS:

1. Add the hosted zone ARN in [infra/prod.tfvars](infra/prod.tfvars):

```hcl
route53_zone_arns = [
  "arn:aws:route53:::hostedzone/<ZONE_ID>"
]
```

2. Apply Terraform:

```powershell
cd C:\Users\APP_ADMIN\Downloads\eks\infra
terraform plan -var-file prod.tfvars
terraform apply -var-file prod.tfvars
terraform output external_dns_role_arn
```

3. Put the output role ARN into [values/external-dns-prod.yaml](values/external-dns-prod.yaml).

4. Install ExternalDNS from the bastion:

```bash
helm upgrade --install external-dns external-dns/external-dns \
  --namespace external-dns \
  --create-namespace \
  --version 1.20.0 \
  -f values/external-dns-prod.yaml \
  --wait \
  --timeout 10m
```

Check:

```bash
kubectl logs -n external-dns deploy/external-dns --tail=100
```

## Operations Commands

Run from bastion:

```bash
cd ~/eks-prod
aws eks update-kubeconfig --region ap-south-1 --name educrypt-prod-cluster
kubectl get nodes
kubectl get pods -A
helm list -A
```

Check app:

```bash
kubectl get all -n prod
kubectl describe deploy -n prod auth-service
kubectl logs -n prod deploy/auth-service --tail=100
```

Restart a deployment:

```bash
kubectl rollout restart deployment/auth-service -n prod
kubectl rollout status deployment/auth-service -n prod
```

Upgrade app values:

```bash
helm upgrade educrypt-apps ./charts/educrypt-apps \
  --namespace prod \
  -f values/prod.yaml \
  --set namespace.create=false
```

## Safe Teardown

Remove Helm releases first from bastion:

```bash
helm uninstall educrypt-apps -n prod
helm uninstall promtail -n monitoring
helm uninstall loki -n monitoring
helm uninstall monitoring -n monitoring
helm uninstall metrics-server -n kube-system
helm uninstall aws-load-balancer-controller -n kube-system
```

If ExternalDNS is installed:

```bash
helm uninstall external-dns -n external-dns
```

Then destroy Terraform from local laptop:

```powershell
cd C:\Users\APP_ADMIN\Downloads\eks\infra
terraform destroy -var-file prod.tfvars
```

This should not delete the shared VPC/subnets because Terraform does not manage them.

## Remaining Checklist

- Replace QA ECR images with PROD images.
- Add PROD ACM certificate ARN.
- Enable app ingress.
- Add Route53 hosted zone ARN.
- Re-apply Terraform to create ExternalDNS IRSA role.
- Install ExternalDNS.
- Debug `chat-service`, `course-service`, and `home-service` readiness.
- Move Terraform state to S3/DynamoDB backend before long-term production operation.
- Decide whether PROD should continue sharing QA VPC/subnets or move to isolated networking later.
