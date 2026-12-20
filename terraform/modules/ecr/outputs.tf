# =============================================================================
# modules/ecr/outputs.tf — Values this module hands back to the caller
# =============================================================================
# The root main.tf reads these as module.ecr.<output_name>.
# =============================================================================

# Full address used with `docker tag` / `docker push`, e.g.
# 123456789012.dkr.ecr.us-east-2.amazonaws.com/eks-lab/employee-api
output "repository_url" {
  value = aws_ecr_repository.this.repository_url
}

output "repository_arn" {
  value = aws_ecr_repository.this.arn
}

output "repository_name" {
  value = aws_ecr_repository.this.name
}
