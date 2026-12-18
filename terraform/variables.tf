variable "aws_region" {
  description = "AWS region for the EKS lab"
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "eks-lab"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "lab"
}

variable "kubernetes_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
}

variable "public_access_cidrs" {
  description = "Allowed public API endpoint CIDRs"
  type        = list(string)
}