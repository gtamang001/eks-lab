# =============================================================================
# variables.tf — Input variables for the root configuration
# =============================================================================
# Variables are the "knobs" of this Terraform project. Their values come from:
#   - the `default` below (if one is given), or
#   - terraform.tfvars (copy terraform.tfvars.example to create it), or
#   - the command line: terraform apply -var="aws_region=us-west-2"
#
# Variables WITHOUT a default (kubernetes_version, public_access_cidrs) are
# required: Terraform will prompt for them or fail if they are not set.
#
# Elsewhere in the code a variable is referenced as `var.<name>`.
# =============================================================================

# The AWS region everything is deployed into. Used by providers.tf and to
# build the S3 bucket name in main.tf.
variable "aws_region" {
  description = "AWS region for the EKS lab"
  type        = string
  default     = "us-east-2"
}

# A short name used as a prefix for almost every resource (VPC, cluster,
# IAM roles, ECR repo, S3 bucket...). It is also the EKS cluster's name.
variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "eks-lab"
}

# Only used as a tag (Environment = lab) on every resource, via providers.tf.
variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "lab"
}

# REQUIRED. Kubernetes version of the EKS control plane AND the worker nodes,
# e.g. "1.36". Also used to choose compatible add-on versions (modules/eks).
variable "kubernetes_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
}

# REQUIRED. List of IP ranges (CIDRs) allowed to reach the Kubernetes API
# (the endpoint `kubectl` talks to) over the internet. Normally just your own
# public IP, written as "x.x.x.x/32".
variable "public_access_cidrs" {
  description = "Allowed public API endpoint CIDRs"
  type        = list(string)
}
