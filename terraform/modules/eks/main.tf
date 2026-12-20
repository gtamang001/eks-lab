# =============================================================================
# modules/eks/main.tf — The EKS cluster (Kubernetes control plane)
# =============================================================================
# EKS (Elastic Kubernetes Service) runs the Kubernetes "control plane" for
# you: the API server that `kubectl` talks to, the scheduler, and etcd (the
# cluster database). AWS manages these machines; you never see them.
#
# This file creates ONLY the control plane. The machines that actually run
# your pods are created in nodegroup.tf, and the core add-ons in addons.tf.
#
#   aws_eks_cluster.this ──► aws_eks_node_group.workers ──► aws_eks_addon.this
#
# Depends on (all passed in from the root main.tf):
#   - var.cluster_role_arn → IAM role from modules/iam (eks_cluster)
#   - var.subnet_ids       → subnets from modules/network
# Creating the cluster takes about 10 minutes.
# =============================================================================

resource "aws_eks_cluster" "this" {
  # The cluster name, e.g. "eks-lab". Used by
  # `aws eks update-kubeconfig --name eks-lab`.
  name = var.project_name

  # IAM role EKS assumes to manage AWS resources on the cluster's behalf
  # (e.g. network interfaces in your VPC).
  role_arn = var.cluster_role_arn

  # Kubernetes version of the control plane, e.g. "1.36".
  version = var.kubernetes_version

  # Networking: where the cluster's network interfaces go and who can reach
  # the Kubernetes API.
  vpc_config {
    subnet_ids = var.subnet_ids

    # The API is reachable both from inside the VPC (private: used by the
    # worker nodes) and from the internet (public: used by your kubectl).
    endpoint_private_access = true
    endpoint_public_access  = true

    # ...but the public endpoint only accepts these IP ranges (your IP).
    public_access_cidrs = var.public_access_cidrs
  }

  # Who is allowed to use the cluster.
  access_config {
    # "API" = permissions are managed with EKS access entries (an AWS API),
    # not the older aws-auth ConfigMap inside Kubernetes.
    authentication_mode = "API"

    # Automatically give the IAM identity that ran `terraform apply` full
    # admin rights in the cluster, so you can use kubectl immediately.
    bootstrap_cluster_creator_admin_permissions = true
  }

  # STANDARD support = 14 months per Kubernetes version. After that the
  # cluster is auto-upgraded instead of moving to paid EXTENDED support.
  upgrade_policy {
    support_type = "STANDARD"
  }

  tags = {
    Name = var.project_name
  }
}
