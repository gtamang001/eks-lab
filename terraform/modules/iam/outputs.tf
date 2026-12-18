output "cluster_role_arn" {
  description = "ARN of the EKS cluster IAM role"
  value       = aws_iam_role.eks_cluster.arn

  depends_on = [
    aws_iam_role_policy_attachment.eks_cluster
  ]
}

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

output "load_balancer_controller_role_arn" {
  value = aws_iam_role.load_balancer_controller.arn

  depends_on = [
    aws_iam_role_policy_attachment.load_balancer_controller
  ]
}

output "employee_api_role_arn" {
  value = aws_iam_role.employee_api.arn

  depends_on = [
    aws_iam_role_policy_attachment.employee_api
  ]
}

output "ebs_csi_role_arn" {
  value = aws_iam_role.ebs_csi.arn

  depends_on = [
    aws_iam_role_policy_attachment.ebs_csi
  ]
}