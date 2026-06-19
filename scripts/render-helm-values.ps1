param(
    [Parameter(Mandatory = $false)]
    [string]$TerraformDir = "infra",

    [Parameter(Mandatory = $false)]
    [string]$ProdCertificateArn,

    [Parameter(Mandatory = $false)]
    [string]$ExternalDnsRoleArn
)

$ErrorActionPreference = "Stop"

$outputs = terraform "-chdir=$TerraformDir" output -json | ConvertFrom-Json

$vpcId = $outputs.vpc_id.value
$clusterName = $outputs.cluster_name.value
$albRoleArn = $outputs.aws_load_balancer_controller_role_arn.value

if ($outputs.PSObject.Properties.Name -contains "external_dns_role_arn") {
    $externalDnsOutput = $outputs.external_dns_role_arn.value
    if ($externalDnsOutput) {
        $ExternalDnsRoleArn = $externalDnsOutput
    }
}

$albValuesPath = "values/aws-load-balancer-controller-prod.yaml"
$albValues = Get-Content -Raw $albValuesPath
$albValues = $albValues `
    -replace 'clusterName: .*', "clusterName: $clusterName" `
    -replace 'vpcId: .*', "vpcId: $vpcId" `
    -replace 'eks.amazonaws.com/role-arn: .*', "eks.amazonaws.com/role-arn: $albRoleArn"
$albValues | Set-Content -Encoding utf8 $albValuesPath

if ($ExternalDnsRoleArn) {
    $externalDnsPath = "values/external-dns-prod.yaml"
    $externalDnsValues = Get-Content -Raw $externalDnsPath
    $externalDnsValues = $externalDnsValues `
        -replace 'eks.amazonaws.com/role-arn: .*', "eks.amazonaws.com/role-arn: $ExternalDnsRoleArn"
    $externalDnsValues | Set-Content -Encoding utf8 $externalDnsPath
}

if ($ProdCertificateArn) {
    $prodValuesPath = "values/prod.yaml"
    $prodValues = Get-Content -Raw $prodValuesPath
    $prodValues = $prodValues `
        -replace 'alb.ingress.kubernetes.io/certificate-arn: .*', "alb.ingress.kubernetes.io/certificate-arn: $ProdCertificateArn"
    $prodValues | Set-Content -Encoding utf8 $prodValuesPath
}

Write-Host "Updated Helm values from Terraform outputs."
Write-Host "Cluster: $clusterName"
Write-Host "VPC: $vpcId"
Write-Host "AWS Load Balancer Controller role: $albRoleArn"

if (-not $ExternalDnsRoleArn) {
    Write-Host "ExternalDNS role is still unset. Add route53_zone_arns in infra/prod.tfvars and re-apply Terraform, or pass -ExternalDnsRoleArn."
}

if (-not $ProdCertificateArn) {
    Write-Host "PROD ACM certificate ARN is still unset. Pass -ProdCertificateArn when ready."
}
