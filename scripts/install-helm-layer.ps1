param(
    [Parameter(Mandatory = $false)]
    [string]$ClusterName = "educrypt-prod-cluster",

    [Parameter(Mandatory = $false)]
    [string]$Region = "ap-south-1",

    [Parameter(Mandatory = $false)]
    [switch]$SkipExternalDns
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command aws -ErrorAction SilentlyContinue)) {
    throw "aws CLI is not installed or not in PATH."
}

if (-not (Get-Command kubectl -ErrorAction SilentlyContinue)) {
    throw "kubectl is not installed or not in PATH."
}

if (-not (Get-Command helm -ErrorAction SilentlyContinue)) {
    throw "helm is not installed or not in PATH."
}

aws sts get-caller-identity | Out-Host
aws eks update-kubeconfig --region $Region --name $ClusterName | Out-Host
kubectl get nodes -o wide | Out-Host

helm repo add eks https://aws.github.io/eks-charts
helm repo add external-dns https://kubernetes-sigs.github.io/external-dns/
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller `
    --namespace kube-system `
    --version 3.4.0 `
    -f values/aws-load-balancer-controller-prod.yaml `
    --wait `
    --timeout 10m

helm upgrade --install metrics-server metrics-server/metrics-server `
    --namespace kube-system `
    --version 3.13.1 `
    -f values/metrics-server-prod.yaml `
    --wait `
    --timeout 10m

if (-not $SkipExternalDns) {
    helm upgrade --install external-dns external-dns/external-dns `
        --namespace external-dns `
        --create-namespace `
        --version 1.20.0 `
        -f values/external-dns-prod.yaml `
        --wait `
        --timeout 10m
}

helm upgrade --install monitoring prometheus-community/kube-prometheus-stack `
    --namespace monitoring `
    --create-namespace `
    --version 83.4.2 `
    -f values/monitoring-prod.yaml `
    --wait `
    --timeout 15m

helm upgrade --install loki grafana/loki-stack `
    --namespace monitoring `
    --version 2.10.3 `
    -f values/loki-prod.yaml `
    --wait `
    --timeout 10m

helm upgrade --install promtail grafana/promtail `
    --namespace monitoring `
    --version 6.17.1 `
    -f values/promtail-prod.yaml `
    --wait `
    --timeout 10m

helm upgrade --install educrypt-apps ./charts/educrypt-apps `
    --namespace prod `
    --create-namespace `
    -f values/prod.yaml `
    --wait `
    --timeout 10m

kubectl get pods -A
kubectl get ingress -A
