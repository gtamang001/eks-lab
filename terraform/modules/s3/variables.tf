# =============================================================================
# modules/s3/variables.tf — Inputs to the S3 module
# =============================================================================
# Values are passed in from the root main.tf (module "s3" { ... }).
# =============================================================================

# Name of the bucket. Must be unique across every AWS account in the world,
# which is why the root module adds the account ID and region to it.
variable "bucket_name" {
  type = string
}

# If true, `terraform destroy` empties the bucket before deleting it.
# Defaults to false (safer): deleting a non-empty bucket would then fail.
variable "force_destroy" {
  type    = bool
  default = false
}
