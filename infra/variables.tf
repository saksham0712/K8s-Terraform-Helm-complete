variable "aws_region" {
  type        = string
  description = "AWS region for the PROD EKS cluster."
}

variable "cluster_name" {
  type        = string
  description = "PROD EKS cluster name."
}

variable "environment" {
  type        = string
  description = "Environment name."
  default     = "prod"
}

variable "vpc_id" {
  type        = string
  description = "Existing VPC ID where the PROD EKS cluster will be created."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Existing private subnet IDs for the PROD EKS control plane and node groups."
}

variable "node_groups" {
  type = map(object({
    instance_types = list(string)
    min_size       = number
    max_size       = number
    desired_size   = number
    disk_size      = number
    capacity_type  = string
    labels         = map(string)
  }))
  description = "Managed node group definitions."
}

variable "route53_zone_arns" {
  type        = list(string)
  description = "Route53 hosted zone ARNs ExternalDNS can manage."
  default     = []
}

variable "cluster_admin_principal_arns" {
  type        = list(string)
  description = "IAM principals that should get Kubernetes cluster-admin access through EKS access entries."
  default     = []
}

variable "cluster_endpoint_allowed_cidrs" {
  type        = list(string)
  description = "CIDR blocks allowed to reach the private EKS Kubernetes API endpoint."
  default     = []
}

variable "tags" {
  type        = map(string)
  description = "Common AWS resource tags."
  default     = {}
}
