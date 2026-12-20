# =============================================================================
# modules/eks/nodegroup.tf — Worker nodes (EC2 machines that run your pods)
# =============================================================================
# A "managed node group" is a set of EC2 instances that EKS creates, joins to
# the cluster, patches and replaces for you. Behind the scenes AWS creates an
# EC2 Auto Scaling Group to keep the right number of instances running.
#
# Depends on:
#   - aws_eks_cluster.this (main.tf) → nodes need a cluster to join
#   - var.node_role_arn  → IAM role from modules/iam (eks_node) that lets the
#                          instances join the cluster, pull images from ECR
#                          and configure pod networking
#   - var.subnet_ids     → subnets from modules/network
# Used by: aws_eks_addon.this (addons.tf) waits for these nodes to exist.
# =============================================================================

resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.project_name}-workers"

  node_role_arn = var.node_role_arn
  subnet_ids    = var.subnet_ids

  # Kubernetes version of the kubelet on the nodes; kept equal to the
  # control plane version.
  version = var.kubernetes_version

  # EC2 instance size(s), e.g. t3.medium = 2 vCPU, 4 GiB RAM.
  instance_types = var.instance_types

  # ON_DEMAND = regular pay-per-hour instances (SPOT would be cheaper but
  # AWS can take them back at short notice).
  capacity_type = "ON_DEMAND"

  # Operating system image for the nodes: Amazon Linux 2023, x86_64 CPUs.
  ami_type = "AL2023_x86_64_STANDARD"

  # Size of each node's root disk in GiB.
  disk_size = var.node_disk_size

  # How many nodes to run. The number of nodes always stays between min_size
  # and max_size; desired_size is how many to run right now.
  scaling_config {
    min_size     = var.min_size
    max_size     = var.max_size
    desired_size = var.desired_size
  }

  # During an upgrade, replace at most one node at a time so the workload
  # keeps running on the others.
  update_config {
    max_unavailable = 1
  }

  # Kubernetes labels added to every node. Pods can use them with a
  # nodeSelector to choose which nodes they run on.
  labels = {
    environment = "lab"
    workload    = "general"
  }

  # AWS tags on the node group resource.
  tags = {
    Name = "${var.project_name}-workers"
  }
}
