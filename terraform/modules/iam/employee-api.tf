# =============================================================================
# modules/iam/employee-api.tf — IAM for the employee-api application
# =============================================================================
# The employee-api pods need to read employees.json from S3. This file gives
# them exactly that permission and nothing more ("least privilege").
#
# Creates:  policy ──┐
#           role ────┴──► attachment (policy attached to role)
#
# Depends on: module.s3 (outside this module) for the bucket ARN and object
#             key, passed in from the root main.tf as variables.
# Used by: pod-identity.tf (association "employee_api"), which gives the role
#          to the "employee-api" service account in the "employee" namespace.
# =============================================================================

# -----------------------------------------------------------------------------
# Permission policy: allow s3:GetObject (download) on ONE file only, e.g.
# arn:aws:s3:::eks-lab-123456789012-us-east-2/employees.json
# The app cannot list, upload or delete anything.
# Depends on: var.employee_s3_bucket_arn, var.employee_s3_object_key
#             (both come from module.s3).
# -----------------------------------------------------------------------------
resource "aws_iam_policy" "employee_api" {
  name = "${var.project_name}-employee-api-policy"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "s3:GetObject"
        ]

        Resource = [
          "${var.employee_s3_bucket_arn}/${var.employee_s3_object_key}"
        ]
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# Role assumed by the employee-api pods through EKS Pod Identity
# ("pods.eks.amazonaws.com"). sts:TagSession is required by Pod Identity.
# Depends on: nothing.
# -----------------------------------------------------------------------------
resource "aws_iam_role" "employee_api" {
  name = "${var.project_name}-employee-api-role"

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
# Attach the S3 read policy to the role.
# Depends on: aws_iam_role.employee_api and aws_iam_policy.employee_api.
# -----------------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "employee_api" {
  role       = aws_iam_role.employee_api.name
  policy_arn = aws_iam_policy.employee_api.arn
}
