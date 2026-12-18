resource "aws_iam_policy" "load_balancer_controller" {
  name = "${var.project_name}-load-balancer-controller"

  policy = file(
    "${path.module}/policies/aws-load-balancer-controller.json"
  )
}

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

resource "aws_iam_role_policy_attachment" "load_balancer_controller" {
  role = aws_iam_role.load_balancer_controller.name

  policy_arn = aws_iam_policy.load_balancer_controller.arn
}