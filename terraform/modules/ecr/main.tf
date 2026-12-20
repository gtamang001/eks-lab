# =============================================================================
# modules/ecr/main.tf — Private Docker image repository (Amazon ECR)
# =============================================================================
# ECR (Elastic Container Registry) is AWS's version of Docker Hub. You build
# the employee-api image from ../application, `docker push` it here, and the
# EKS worker nodes pull it from here when they start the pods.
#
# Depends on: nothing (only input variables).
# Pull access for the nodes comes from the AmazonEC2ContainerRegistryPullOnly
# policy attached to the node role in modules/iam/main.tf.
# =============================================================================

resource "aws_ecr_repository" "this" {
  # Repository name, e.g. "eks-lab/employee-api". The "/" is just part of the
  # name; it groups repositories by project.
  name = "${var.project_name}/${var.repository_name}"

  # IMMUTABLE = once a tag (e.g. "v1") is pushed, it can never be overwritten.
  # Every new build must use a new tag, so "v1" always means the same image.
  image_tag_mutability = "IMMUTABLE"

  # Scan every pushed image for known security vulnerabilities (CVEs).
  image_scanning_configuration {
    scan_on_push = true
  }

  # Encrypt stored images with AWS-managed AES-256 keys.
  encryption_configuration {
    encryption_type = "AES256"
  }

  # Allows `terraform destroy` to delete the repository even if it still
  # contains images. Convenient for a lab.
  force_delete = true
}
