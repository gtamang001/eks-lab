output "aws_account_id" {
  description = "Current AWS account ID"
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "Configured AWS region"
  value       = var.aws_region
}

output "availability_zones" {
  description = "Available AZs in the region"
  value       = data.aws_availability_zones.available.names
}

output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "public_subnet_cidrs" {
  value = module.network.public_subnet_cidrs
}

output "public_route_table_id" {
  value = module.network.public_route_table_id
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_security_group_id" {
  value = module.eks.cluster_security_group_id
}

output "cluster_oidc_issuer" {
  value = module.eks.cluster_oidc_issuer
}

output "cluster_version" {
  value = module.eks.cluster_version
}

output "node_group_name" {
  value = module.eks.node_group_name
}

output "node_group_status" {
  value = module.eks.node_group_status
}

output "autoscaling_group_names" {
  value = module.eks.autoscaling_group_names
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "ecr_repository_name" {
  value = module.ecr.repository_name
}

output "load_balancer_controller_role_arn" {
  value = module.iam.load_balancer_controller_role_arn
}

output "load_balancer_controller_association_id" {
  value = aws_eks_pod_identity_association.load_balancer_controller.association_id
}

output "s3_bucket_name" {
  value = module.s3.bucket_name
}

output "s3_bucket_arn" {
  value = module.s3.bucket_arn
}

output "s3_object_key" {
  value = module.s3.object_key
}

output "employee_api_role_arn" {
  value = module.iam.employee_api_role_arn
}

output "employee_api_association_id" {
  value = aws_eks_pod_identity_association.employee_api.association_id
}