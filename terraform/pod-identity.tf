resource "aws_eks_pod_identity_association" "load_balancer_controller" {
  cluster_name = module.eks.cluster_name

  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"

  role_arn = module.iam.load_balancer_controller_role_arn

  depends_on = [
    module.eks,
    module.iam
  ]
}

resource "aws_eks_pod_identity_association" "employee_api" {
  cluster_name = module.eks.cluster_name

  namespace       = "employee"
  service_account = "employee-api"

  role_arn = module.iam.employee_api_role_arn
}

resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name = module.eks.cluster_name

  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"

  role_arn = module.iam.ebs_csi_role_arn
}