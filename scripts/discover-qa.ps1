param(
    [Parameter(Mandatory = $true)]
    [string]$Region,

    [Parameter(Mandatory = $false)]
    [string]$ClusterName,

    [Parameter(Mandatory = $false)]
    [string]$BastionInstanceId = "i-004e8c5406fbf95ae",

    [Parameter(Mandatory = $false)]
    [string]$OutputDir = "out\qa-discovery"
)

$ErrorActionPreference = "Stop"

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

function Write-JsonFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][scriptblock]$Command
    )

    Write-Host "Writing $Path"
    & $Command | Out-File -Encoding utf8 -FilePath $Path
}

Write-JsonFile "$OutputDir\aws-identity.json" {
    aws sts get-caller-identity --output json
}

Write-JsonFile "$OutputDir\bastion.json" {
    aws ec2 describe-instances `
        --region $Region `
        --instance-ids $BastionInstanceId `
        --output json
}

if (-not $ClusterName) {
    $clustersJson = aws eks list-clusters --region $Region --output json
    $clustersJson | Out-File -Encoding utf8 -FilePath "$OutputDir\eks-clusters.json"
    $clusters = ($clustersJson | ConvertFrom-Json).clusters

    if ($clusters.Count -eq 1) {
        $ClusterName = $clusters[0]
        Write-Host "Using only discovered cluster: $ClusterName"
    } else {
        Write-Host "Discovered clusters:"
        $clusters | ForEach-Object { Write-Host " - $_" }
        throw "Pass -ClusterName when more than one EKS cluster exists in the region."
    }
}

Write-JsonFile "$OutputDir\eks-cluster.json" {
    aws eks describe-cluster --region $Region --name $ClusterName --output json
}

Write-JsonFile "$OutputDir\eks-addons.json" {
    aws eks list-addons --region $Region --cluster-name $ClusterName --output json
}

$nodegroupsJson = aws eks list-nodegroups --region $Region --cluster-name $ClusterName --output json
$nodegroupsJson | Out-File -Encoding utf8 -FilePath "$OutputDir\eks-nodegroups.json"
$nodegroups = ($nodegroupsJson | ConvertFrom-Json).nodegroups

foreach ($nodegroup in $nodegroups) {
    Write-JsonFile "$OutputDir\eks-nodegroup-$nodegroup.json" {
        aws eks describe-nodegroup `
            --region $Region `
            --cluster-name $ClusterName `
            --nodegroup-name $nodegroup `
            --output json
    }
}

Write-JsonFile "$OutputDir\ec2-vpcs.json" {
    aws ec2 describe-vpcs --region $Region --output json
}

Write-JsonFile "$OutputDir\ec2-subnets.json" {
    aws ec2 describe-subnets --region $Region --output json
}

Write-JsonFile "$OutputDir\ec2-security-groups.json" {
    aws ec2 describe-security-groups --region $Region --output json
}

if (Get-Command kubectl -ErrorAction SilentlyContinue) {
    Write-Host "Updating local kubeconfig for $ClusterName"
    aws eks update-kubeconfig --region $Region --name $ClusterName | Out-Host

    kubectl get namespaces -o yaml | Out-File -Encoding utf8 -FilePath "$OutputDir\k8s-namespaces.yaml"
    kubectl get ingress -A -o yaml | Out-File -Encoding utf8 -FilePath "$OutputDir\k8s-ingress.yaml"
    kubectl get storageclass -o yaml | Out-File -Encoding utf8 -FilePath "$OutputDir\k8s-storageclasses.yaml"
    kubectl get svc -A -o yaml | Out-File -Encoding utf8 -FilePath "$OutputDir\k8s-services.yaml"
    kubectl get deploy,statefulset,daemonset -A -o yaml | Out-File -Encoding utf8 -FilePath "$OutputDir\k8s-workloads.yaml"
    kubectl get configmap -A -o yaml | Out-File -Encoding utf8 -FilePath "$OutputDir\k8s-configmaps.yaml"
    kubectl get secret -A -o name | Out-File -Encoding utf8 -FilePath "$OutputDir\k8s-secret-names.txt"
} else {
    Write-Host "kubectl not found. Skipping Kubernetes object discovery."
}

if (Get-Command helm -ErrorAction SilentlyContinue) {
    helm list -A -o yaml | Out-File -Encoding utf8 -FilePath "$OutputDir\helm-releases.yaml"
} else {
    Write-Host "helm not found. Skipping Helm release discovery."
}

Write-Host "Discovery complete: $OutputDir"
