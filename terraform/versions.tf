# =============================================================================
# versions.tf — Terraform and provider version requirements
# =============================================================================
# This file does NOT create any AWS resources. It tells Terraform:
#   1. Which version of the Terraform CLI is allowed to run this code.
#   2. Which "providers" (plugins that talk to cloud APIs) to download, and
#      which versions of them are acceptable.
#
# `terraform init` reads this file and downloads the providers listed here.
# The exact versions it picked are recorded in .terraform.lock.hcl.
# =============================================================================

terraform {
  # The Terraform CLI must be version 1.5.0 or newer.
  required_version = ">= 1.5.0"

  required_providers {
    # The AWS provider is the plugin that turns `resource "aws_..."` blocks
    # into real AWS API calls.
    # "~> 6.0" means "any 6.x version" (6.0, 6.1, ...) but never 7.0, which
    # could contain breaking changes.
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}
