# =============================================================================
# modules/iam/variables.tf — Inputs to the IAM module
# =============================================================================
# Values are passed in from the root main.tf (module "iam" { ... }).
# The two S3 variables come from module.s3's outputs, which is why Terraform
# creates the S3 bucket and file BEFORE this module's employee-api policy.
# =============================================================================

# Prefix for every IAM role and policy name, e.g. "eks-lab-node-role".
variable "project_name" {
  description = "Project name used for IAM role naming"
  type        = string
}

# From module.s3: ARN of the bucket holding employees.json.
variable "employee_s3_bucket_arn" {
  type = string
}

# From module.s3: path of the file inside the bucket ("employees.json").
variable "employee_s3_object_key" {
  type = string
}
