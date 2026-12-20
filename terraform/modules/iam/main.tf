# =============================================================================
# modules/iam/main.tf — IAM roles for the EKS cluster and worker nodes
# =============================================================================
# IAM quick primer:
#   - An IAM ROLE is an identity with permissions that a trusted party can
#     temporarily "assume" (take on). It has no password or long-lived keys.
#   - The role's TRUST POLICY (assume_role_policy) says WHO may assume it.
#   - Attached PERMISSION POLICIES say WHAT the role is allowed to do.
#
# This file creates two roles:
#   eks_cluster → used by the EKS service to run the control plane
#   eks_node    → used by the EC2 worker instances
#
# Other roles in this module live in their own files:
#   load-balancer-controller.tf, ebs-csi.tf, employee-api.tf
#
# Depends on: nothing outside this module.
# Used by: module.eks (via outputs.tf: cluster_role_arn, node_role_arn).
# =============================================================================

# -----------------------------------------------------------------------------
# Cluster role: assumed by the EKS service itself ("eks.amazonaws.com").
# jsonencode() turns the Terraform map below into the JSON text IAM expects.
# Depends on: nothing.
# -----------------------------------------------------------------------------
resource "aws_iam_role" "eks_cluster" {
  name = "${var.project_name}-cluster-role"

  # Trust policy: only the EKS service may assume this role.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "eks.amazonaws.com"
        }

        Action = "sts:AssumeRole"
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# Give the cluster role its permissions by attaching the AWS-managed
# AmazonEKSClusterPolicy (lets EKS manage network interfaces, security groups
# and other resources the control plane needs).
# Depends on: aws_iam_role.eks_cluster.
# -----------------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "eks_cluster" {
  role = aws_iam_role.eks_cluster.name

  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

# -----------------------------------------------------------------------------
# Node role: assumed by the EC2 worker instances ("ec2.amazonaws.com").
# Depends on: nothing.
# -----------------------------------------------------------------------------
resource "aws_iam_role" "eks_node" {
  name = "${var.project_name}-node-role"

  # Trust policy: only EC2 instances may assume this role.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "ec2.amazonaws.com"
        }

        Action = "sts:AssumeRole"
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# Attach the three AWS-managed policies every EKS worker node needs.
# for_each creates one attachment per policy name:
#   AmazonEKSWorkerNodePolicy          → join the cluster and talk to EKS
#   AmazonEC2ContainerRegistryPullOnly → pull container images from ECR
#   AmazonEKS_CNI_Policy               → let the vpc-cni add-on give pods
#                                        IP addresses from the VPC
# Depends on: aws_iam_role.eks_node.
# -----------------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "eks_node" {
  for_each = toset([
    "AmazonEKSWorkerNodePolicy",
    "AmazonEC2ContainerRegistryPullOnly",
    "AmazonEKS_CNI_Policy"
  ])

  role = aws_iam_role.eks_node.name

  policy_arn = "arn:aws:iam::aws:policy/${each.value}"
}
