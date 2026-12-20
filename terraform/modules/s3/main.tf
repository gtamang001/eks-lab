# =============================================================================
# modules/s3/main.tf — S3 bucket holding the employee-api's data file
# =============================================================================
# Creates:
#   S3 bucket ──► public access block   (make sure it can never be public)
#             ──► encryption settings   (encrypt everything stored in it)
#             ──► employees.json object (the data the app serves)
#
# The employee-api pods read employees.json at runtime, using the IAM role
# from modules/iam/employee-api.tf (linked to the pods in pod-identity.tf).
#
# Inputs come from the root main.tf (module "s3").
# =============================================================================

# -----------------------------------------------------------------------------
# The bucket itself: a container for files ("objects") in S3.
# Depends on: nothing (only input variables).
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name

  # true = `terraform destroy` deletes the bucket even if it still has files.
  force_destroy = var.force_destroy
}

# -----------------------------------------------------------------------------
# Public access block: turns on all four "block public access" safety
# switches so nothing in this bucket can accidentally be made public, whether
# through object ACLs or a bucket policy.
# Depends on: aws_s3_bucket.this.
# -----------------------------------------------------------------------------
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# -----------------------------------------------------------------------------
# Default encryption: every object stored in the bucket is encrypted at rest
# with S3-managed keys (AES-256, also called SSE-S3). Free of charge.
# Depends on: aws_s3_bucket.this.
# -----------------------------------------------------------------------------
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# -----------------------------------------------------------------------------
# employees.json: the sample data file, uploaded by Terraform.
# jsonencode() converts the Terraform list below into a JSON text string.
# Depends on:
#   - aws_s3_bucket.this (the bucket it goes in)
#   - the encryption and public-access-block settings (listed in depends_on so
#     the file is only uploaded once the bucket is locked down and encrypted;
#     Terraform could not work that out on its own because this block does
#     not reference them).
# -----------------------------------------------------------------------------
resource "aws_s3_object" "employees" {
  bucket       = aws_s3_bucket.this.id
  key          = "employees.json"
  content_type = "application/json"

  content = jsonencode([
    {
      id         = 201
      name       = "David"
      department = "Cloud Engineering"
    },
    {
      id         = 202
      name       = "Sarah"
      department = "Platform Engineering"
    },
    {
      id         = 203
      name       = "James"
      department = "Security Engineering"
    }
  ])

  depends_on = [
    aws_s3_bucket_server_side_encryption_configuration.this,
    aws_s3_bucket_public_access_block.this
  ]
}
