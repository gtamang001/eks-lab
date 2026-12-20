# =============================================================================
# modules/s3/outputs.tf — Values this module hands back to the caller
# =============================================================================
# The root main.tf reads these as module.s3.<output_name>.
# bucket_arn and object_key are passed into module "iam" so the employee-api
# role can be given read access to exactly this one file.
# =============================================================================

# The bucket's name (for an S3 bucket, its ID and its name are the same).
output "bucket_name" {
  value = aws_s3_bucket.this.id
}

# ARN = Amazon Resource Name, a unique ID used in IAM policies,
# e.g. "arn:aws:s3:::eks-lab-123456789012-us-east-2".
output "bucket_arn" {
  value = aws_s3_bucket.this.arn
}

# The path of the data file inside the bucket: "employees.json".
output "object_key" {
  value = aws_s3_object.employees.key
}
