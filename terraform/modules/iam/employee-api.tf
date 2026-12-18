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

resource "aws_iam_role_policy_attachment" "employee_api" {
  role       = aws_iam_role.employee_api.name
  policy_arn = aws_iam_policy.employee_api.arn
}