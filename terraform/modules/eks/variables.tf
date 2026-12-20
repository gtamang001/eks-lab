# =============================================================================
# modules/eks/variables.tf — Inputs to the EKS module
# =============================================================================
# Values are passed in from the root main.tf (module "eks" { ... }).
# Several of them come from other modules: cluster_role_arn and node_role_arn
# from module.iam, and subnet_ids from module.network. That is what makes
# Terraform create the IAM and network pieces BEFORE the cluster.
# =============================================================================

# ---- Cluster (control plane) -------------------------------------------------

# Also used as the cluster name.
variable "project_name" {
  description = "Name of the EKS cluster"
  type        = string
}

# From module.iam: the role EKS uses to manage AWS resources for the cluster.
variable "cluster_role_arn" {
  description = "IAM role ARN for the EKS control plane"
  type        = string
}

# From module.network: used by both the control plane and the worker nodes.
variable "subnet_ids" {
  description = "Subnets used by the EKS cluster"
  type        = list(string)
}

# Used for the control plane, the nodes and choosing add-on versions.
variable "kubernetes_version" {
  description = "EKS Kubernetes version"
  type        = string
}

# IPs allowed to reach the public Kubernetes API endpoint.
variable "public_access_cidrs" {
  description = "CIDRs allowed to access the public API endpoint"
  type        = list(string)
}

# ---- Worker nodes (node group) ----------------------------------------------

# From module.iam: the role the EC2 worker instances run with.
variable "node_role_arn" {
  description = "IAM role ARN for EKS worker nodes"
  type        = string
}

variable "instance_types" {
  description = "EC2 instance types for the node group"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_disk_size" {
  description = "Worker node root disk size in GiB"
  type        = number
  default     = 20
}

# Smallest number of nodes the group may shrink to.
variable "min_size" {
  type    = number
  default = 1
}

# Largest number of nodes the group may grow to.
variable "max_size" {
  type    = number
  default = 2
}

# Number of nodes to run right now (between min_size and max_size).
variable "desired_size" {
  type    = number
  default = 1
}
