# =============================================================================
# providers.tf — AWS provider configuration
# =============================================================================
# Configures HOW Terraform connects to AWS. No resources are created here.
#
# Credentials are not stored in this file. The AWS provider picks them up
# automatically from your environment (e.g. `aws configure`, AWS_PROFILE,
# or AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY environment variables).
#
# Depends on:
#   - var.aws_region, var.project_name, var.environment (see variables.tf)
# =============================================================================

provider "aws" {
  # Every resource in this project is created in this AWS region.
  region = var.aws_region

  # default_tags are added automatically to EVERY AWS resource this provider
  # creates. That makes it easy to find (and bill) everything that belongs to
  # this lab in the AWS console, e.g. by filtering on Project = eks-lab.
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Purpose     = "Learning"
    }
  }
}
