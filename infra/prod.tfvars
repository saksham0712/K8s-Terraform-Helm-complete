aws_region   = "ap-south-1"
cluster_name = "educrypt-prod-cluster"
environment  = "prod"

vpc_id = "vpc-3d7c1954"

private_subnet_ids = [
  "subnet-0293da99c24e3dac7",
  "subnet-0b6ed17b309134179",
  "subnet-03992fae55793dc74"
]

node_groups = {
  prod_small = {
    instance_types = ["t4g.medium"]
    min_size       = 1
    max_size       = 3
    desired_size   = 1
    disk_size      = 50
    capacity_type  = "ON_DEMAND"
    labels = {
      workload = "small"
    }
  }

  prod_apps = {
    instance_types = ["c7g.xlarge"]
    min_size       = 1
    max_size       = 5
    desired_size   = 1
    disk_size      = 80
    capacity_type  = "ON_DEMAND"
    labels = {
      workload = "apps"
    }
  }
}

# Example:
# route53_zone_arns = ["arn:aws:route53:::hostedzone/Z0123456789ABCDEFGHIJ"]
route53_zone_arns = []

cluster_admin_principal_arns = [
  "arn:aws:iam::410477564402:user/eks-bastion"
]

cluster_endpoint_allowed_cidrs = [
  "172.31.1.159/32"
]

tags = {
  Name = "educrypt-prod"
}
