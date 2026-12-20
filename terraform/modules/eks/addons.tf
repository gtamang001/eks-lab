# =============================================================================
# modules/eks/addons.tf — EKS add-ons (core cluster software managed by AWS)
# =============================================================================
# A fresh EKS cluster needs some system software before regular pods can work.
# EKS "add-ons" install and update it for you:
#
#   vpc-cni                → gives every pod an IP address from the VPC
#   coredns                → DNS inside the cluster (service-name lookups)
#   kube-proxy             → routes traffic to Kubernetes Services
#   eks-pod-identity-agent → hands AWS credentials to pods
#                            (needed by the associations in pod-identity.tf)
#   aws-ebs-csi-driver     → lets pods use EBS disks as persistent storage
#
# Depends on:
#   - aws_eks_cluster.this       → add-ons are installed into the cluster
#   - aws_eks_node_group.workers → add-ons run as pods, so nodes must exist
# =============================================================================

# -----------------------------------------------------------------------------
# Data source: asks AWS "what is the newest version of each add-on that works
# with our Kubernetes version?" Nothing is created here.
# for_each over the set runs one lookup per add-on name.
# Depends on: var.kubernetes_version only.
# -----------------------------------------------------------------------------
data "aws_eks_addon_version" "this" {
  for_each = toset([
    "vpc-cni",
    "coredns",
    "kube-proxy",
    "eks-pod-identity-agent",
    "aws-ebs-csi-driver"
  ])

  addon_name         = each.value
  kubernetes_version = var.kubernetes_version
  most_recent        = true
}

# -----------------------------------------------------------------------------
# Install each add-on. Looping over the data source above means one
# aws_eks_addon is created per add-on name: each.key is the add-on name and
# each.value.version is the version found by the lookup.
# Depends on:
#   - data.aws_eks_addon_version.this (which version to install)
#   - aws_eks_cluster.this            (the cluster to install into)
#   - aws_eks_node_group.workers      (explicit depends_on: without nodes,
#     add-ons such as coredns cannot start and Terraform would wait until it
#     times out)
# -----------------------------------------------------------------------------
resource "aws_eks_addon" "this" {
  for_each = data.aws_eks_addon_version.this

  cluster_name  = aws_eks_cluster.this.name
  addon_name    = each.key
  addon_version = each.value.version

  # On first install, overwrite any default copies EKS already put in the
  # cluster. On later updates, keep any settings you changed by hand.
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "PRESERVE"

  depends_on = [
    aws_eks_node_group.workers
  ]
}
