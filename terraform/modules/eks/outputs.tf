# =============================================================================
# modules/eks/outputs.tf — Values this module hands back to the caller
# =============================================================================
# The root main.tf, pod-identity.tf and outputs.tf read these as
# module.eks.<output_name>. Because pod-identity.tf uses cluster_name, the
# pod identity associations are only created after the cluster exists.
# =============================================================================

# ---- Cluster -----------------------------------------------------------------

output "cluster_name" {
  value = aws_eks_cluster.this.name
}

output "cluster_arn" {
  value = aws_eks_cluster.this.arn
}

# HTTPS URL of the Kubernetes API server (what kubectl connects to).
output "cluster_endpoint" {
  value = aws_eks_cluster.this.endpoint
}

# Security group (firewall) EKS created automatically for the control plane
# and nodes. Some attributes are lists, hence the [0].
output "cluster_security_group_id" {
  value = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

# Certificate kubectl uses to verify it is talking to the real API server.
output "cluster_certificate_authority" {
  value = aws_eks_cluster.this.certificate_authority[0].data
}

# OIDC identity provider URL of the cluster (used by IRSA, the older
# alternative to Pod Identity).
output "cluster_oidc_issuer" {
  value = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

output "cluster_version" {
  value = aws_eks_cluster.this.version
}

# ---- Node group --------------------------------------------------------------

output "node_group_name" {
  value = aws_eks_node_group.workers.node_group_name
}

output "node_group_arn" {
  value = aws_eks_node_group.workers.arn
}

# "ACTIVE" when the nodes are healthy.
output "node_group_status" {
  value = aws_eks_node_group.workers.status
}

# Names of the EC2 Auto Scaling Groups AWS created for the node group.
# The value is nested (a list of resources, each with a list of ASGs), so the
# nested `for` expressions pull out the names and flatten() turns the result
# into one simple list.
output "autoscaling_group_names" {
  value = flatten([
    for resource in aws_eks_node_group.workers.resources : [
      for asg in resource.autoscaling_groups :
      asg.name
    ]
  ])
}
