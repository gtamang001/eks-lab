output "cluster_name" {
  value = aws_eks_cluster.this.name
}

output "cluster_arn" {
  value = aws_eks_cluster.this.arn
}

output "cluster_endpoint" {
  value = aws_eks_cluster.this.endpoint
}

output "cluster_security_group_id" {
  value = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "cluster_certificate_authority" {
  value = aws_eks_cluster.this.certificate_authority[0].data
}

output "cluster_oidc_issuer" {
  value = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

output "cluster_version" {
  value = aws_eks_cluster.this.version
}

output "node_group_name" {
  value = aws_eks_node_group.workers.node_group_name
}

output "node_group_arn" {
  value = aws_eks_node_group.workers.arn
}

output "node_group_status" {
  value = aws_eks_node_group.workers.status
}

output "autoscaling_group_names" {
  value = flatten([
    for resource in aws_eks_node_group.workers.resources : [
      for asg in resource.autoscaling_groups :
      asg.name
    ]
  ])
}