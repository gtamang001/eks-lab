# =============================================================================
# modules/iam/load-balancer-controller.tf — IAM for the AWS Load Balancer
# Controller
# =============================================================================
# The AWS Load Balancer Controller runs as a pod in the cluster (installed
# with Helm, see ../../../helm/aws-load-balancer-controller). When you create
# a Kubernetes Ingress, it calls AWS to create an Application Load Balancer,
# target groups, listeners, security groups, etc. This role grants those
# permissions.
#
# Creates:  policy ──┐
#           role ────┴──► attachment (policy attached to role)
#
# Used by: pod-identity.tf (association "load_balancer_controller"), which
#          gives the role to the controller's Kubernetes service account.
# =============================================================================

# -----------------------------------------------------------------------------
# Permission policy: the list of AWS actions the controller may perform.
# It is long, so it lives in its own JSON file (policies/) published by the
# controller project, instead of being written inline.
# Depends on: the file policies/aws-load-balancer-controller.json.
# -----------------------------------------------------------------------------
resource "aws_iam_policy" "load_balancer_controller" {
  name = "${var.project_name}-load-balancer-controller"

  # path.module = the folder of this module, so the path works no matter
  # where `terraform` is run from.
  policy = file(
    "${path.module}/policies/aws-load-balancer-controller.json"
  )
}

# -----------------------------------------------------------------------------
# Role assumed by the controller's pods.
# The trusted principal "pods.eks.amazonaws.com" is EKS Pod Identity: only
# pods linked to this role by a pod identity association can assume it.
# sts:TagSession is required by Pod Identity (it tags the session with the
# cluster, namespace and service account names).
# Depends on: nothing.
# -----------------------------------------------------------------------------
resource "aws_iam_role" "load_balancer_controller" {
  name = "${var.project_name}-load-balancer-controller-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "pods.eks.amazonaws.com"
        }

        Action = [
          "sts:AssumeRole",
          "sts:TagSession"
        ]
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# Attach the policy to the role.
# Depends on: aws_iam_role.load_balancer_controller and
#             aws_iam_policy.load_balancer_controller.
# -----------------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "load_balancer_controller" {
  role = aws_iam_role.load_balancer_controller.name

  policy_arn = aws_iam_policy.load_balancer_controller.arn
}
