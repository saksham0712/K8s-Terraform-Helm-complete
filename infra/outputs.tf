output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "vpc_id" {
  value = var.vpc_id
}

output "private_subnets" {
  value = var.private_subnet_ids
}

output "aws_load_balancer_controller_role_arn" {
  value = module.aws_load_balancer_controller_irsa.iam_role_arn
}

output "external_dns_role_arn" {
  value = try(module.external_dns_irsa[0].iam_role_arn, null)
}

output "eks_secrets_kms_key_arn" {
  value = aws_kms_key.eks.arn
}
