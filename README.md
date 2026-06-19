# EKS QA to PROD Helm Replica

This workspace is for turning the current QA EKS setup into a repeatable PROD setup using Helm.

For the complete end-to-end documentation, see [E2E_PROD_EKS_RUNBOOK.md](E2E_PROD_EKS_RUNBOOK.md).

## Current status

- QA discovery was collected from the bastion `ubuntu@13.201.93.182`.
- Local Helm is installed and the app chart renders/lints successfully.
- Local Terraform is installed.
- Local `kubectl` is not installed.
- Local `helmfile` is not installed.
- Local AWS CLI is installed, but no credentials or default region are currently configured.

## What is codified

- `charts/educrypt-apps`: Helm chart for the Educrypt app deployments, services, HPAs, namespace, and ALB ingress.
- `helmfile.yaml`: desired PROD release order for platform controllers, monitoring, logging, and app workloads.
- `values/prod.yaml`: PROD app values based on the QA running state.
- `values/*-prod.yaml`: PROD values for platform/monitoring releases.
- `out/qa-discovery`: read-only QA discovery output.
- `PROD_REPLICA_NOTES.md`: QA facts and required PROD replacements.

## Required before PROD apply

Create the PROD EKS infrastructure first. This repo is configured to reuse the existing QA VPC/subnets while creating a new PROD EKS control plane, node groups, KMS key, IAM OIDC provider, and IRSA roles. Helm does not create those resources.

Then replace placeholders:

- `REPLACE_WITH_PROD_VPC_ID`
- `REPLACE_WITH_PROD_AWS_LOAD_BALANCER_CONTROLLER_IRSA_ROLE_ARN`
- `REPLACE_WITH_PROD_EXTERNAL_DNS_IRSA_ROLE_ARN`
- `REPLACE_WITH_PROD_ACM_CERTIFICATE_ARN`
- QA ECR image repositories/tags in `values/prod.yaml`, if PROD uses separate images.

Install local tools:

- `kubectl`
- `helmfile`

Configure kubeconfig for the PROD cluster.

## Validate locally

```powershell
helm lint .\charts\educrypt-apps -f .\values\prod.yaml
helm template educrypt-apps .\charts\educrypt-apps -f .\values\prod.yaml
```

## Apply to PROD

After Terraform apply, sync Terraform outputs into the Helm values:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\render-helm-values.ps1
```

If you already have the PROD ACM certificate ARN:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\render-helm-values.ps1 `
  -ProdCertificateArn arn:aws:acm:ap-south-1:410477564402:certificate/<prod-cert-id>
```

Install the Helm layer with plain Helm:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install-helm-layer.ps1
```

If ExternalDNS is not ready yet because the Route53 role was not created:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install-helm-layer.ps1 -SkipExternalDns
```

Or, if `helmfile` is installed:

```powershell
helmfile repos
helmfile -e prod sync
```

## Notes

The discovery scripts are read-only. They collect AWS and Kubernetes metadata so PROD can be built deliberately instead of manually copying cluster state.
