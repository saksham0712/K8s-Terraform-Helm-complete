# PROD EKS Infrastructure

This Terraform stack creates the AWS layer that Helm cannot create:

- Existing VPC and subnets are reused
- EKS control plane
- Managed node groups
- IAM OIDC provider support through the EKS module
- IRSA roles for AWS Load Balancer Controller and ExternalDNS

After this is applied, use the generated outputs to replace the placeholders in `../values/*.yaml`, then run Helmfile.

## Usage

```powershell
cd infra
terraform init
terraform plan -var-file prod.tfvars
terraform apply -var-file prod.tfvars
```

Configure kubeconfig:

```powershell
aws eks update-kubeconfig --region ap-south-1 --name educrypt-prod-cluster
```

Then from the repository root:

```powershell
helmfile repos
helmfile -e prod sync
```

## Required edits

Before apply, review `prod.tfvars`:

- Existing VPC and subnet IDs
- node group sizes and instance types
- allowed access CIDRs
- hosted zone/domain assumptions

The values here reuse the QA VPC/subnets discovered from the running cluster. PROD still creates a separate EKS control plane, node groups, IAM roles, and KMS key.
