# =============================================================================
# modules/iam/outputs.tf — Values this module hands back to the caller
# =============================================================================
# The root main.tf and pod-identity.tf read these as module.iam.<output_name>.
#
# Why some outputs have `depends_on`:
#   A role's ARN is known as soon as the role is created, but the role is not
#   useful until its permission policy is attached. Without depends_on,
#   Terraform could start building the EKS cluster (or a pod identity
#   association) using a role that has no permissions yet, which can make
#   that step fail. depends_on makes anyone using these outputs wait until the
#   policy attachment is finished too.
# =============================================================================

# Used by module.eks for the control plane.
output "cluster_role_arn" {
  description = "ARN of the EKS cluster IAM role"
  value       = aws_iam_role.eks_cluster.arn

  depends_on = [
    aws_iam_role_policy_attachment.eks_cluster
  ]
}

# Used by module.eks for the worker node group.
output "node_role_arn" {
  description = "ARN of the EKS worker node IAM role"
  value       = aws_iam_role.eks_node.arn

  depends_on = [
    aws_iam_role_policy_attachment.eks_node
  ]
}

output "cluster_role_name" {
  value = aws_iam_role.eks_cluster.name
}

output "node_role_name" {
  value = aws_iam_role.eks_node.name
}

# Used by pod-identity.tf (load_balancer_controller association).
output "load_balancer_controller_role_arn" {
  value = aws_iam_role.load_balancer_controller.arn

  depends_on = [
    aws_iam_role_policy_attachment.load_balancer_controller
  ]
}

# Used by pod-identity.tf (employee_api association).
output "employee_api_role_arn" {
  value = aws_iam_role.employee_api.arn

  depends_on = [
    aws_iam_role_policy_attachment.employee_api
  ]
}

# Used by pod-identity.tf (ebs_csi association).
output "ebs_csi_role_arn" {
  value = aws_iam_role.ebs_csi.arn

  depends_on = [
    aws_iam_role_policy_attachment.ebs_csi
  ]
}
