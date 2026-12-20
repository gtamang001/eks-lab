# =============================================================================
# modules/ecr/variables.tf — Inputs to the ECR module
# =============================================================================
# Values are passed in from the root main.tf (module "ecr" { ... }).
# The repository name becomes "<project_name>/<repository_name>".
# =============================================================================

# First part of the repository name, e.g. "eks-lab".
variable "project_name" {
  type = string
}

# Second part of the repository name, e.g. "employee-api".
variable "repository_name" {
  type = string
}
