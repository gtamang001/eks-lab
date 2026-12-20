# =============================================================================
# pod-identity.tf — EKS Pod Identity associations
# =============================================================================
# Problem: programs running inside Kubernetes pods sometimes need to call AWS
# APIs (create a load balancer, read from S3, create EBS volumes...). They
# need AWS permissions, but we don't want to put access keys inside pods.
#
# Solution: EKS Pod Identity. Each block below says:
#   "Any pod in namespace X that runs as Kubernetes service account Y gets
#    temporary AWS credentials for IAM role Z."
#
# The eks-pod-identity-agent add-on (installed in modules/eks/addons.tf)
# hands those credentials to the pods at runtime. The IAM roles themselves
# are defined in modules/iam and trust "pods.eks.amazonaws.com".
#
# Note: the Kubernetes namespace and service account do NOT have to exist yet.
# They are created later by Helm / kubectl (see ../helm and ../kubernetes).
#
# Depends on (for every association below):
#   - module.eks → the cluster must exist (cluster_name)
#   - module.iam → the IAM role to hand out (role_arn)
# =============================================================================

# -----------------------------------------------------------------------------
# AWS Load Balancer Controller
# Lets the controller (installed with Helm into kube-system) create and manage
# Application Load Balancers for Kubernetes Ingress objects.
# Depends on: module.eks, module.iam (also listed explicitly in depends_on so
#             the whole cluster and all IAM pieces are ready first).
# -----------------------------------------------------------------------------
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

# -----------------------------------------------------------------------------
# employee-api application
# Lets the employee-api pods (namespace "employee") read employees.json from
# the S3 bucket. The role only allows s3:GetObject on that single file.
# Depends on: module.eks (cluster), module.iam (employee-api role).
# -----------------------------------------------------------------------------
resource "aws_eks_pod_identity_association" "employee_api" {
  cluster_name = module.eks.cluster_name

  namespace       = "employee"
  service_account = "employee-api"

  role_arn = module.iam.employee_api_role_arn
}

# -----------------------------------------------------------------------------
# EBS CSI driver
# Lets the aws-ebs-csi-driver add-on create, attach and delete EBS disks when
# a Kubernetes PersistentVolumeClaim asks for storage
# (see ../kubernetes/storage).
# Depends on: module.eks (cluster), module.iam (EBS CSI role).
# -----------------------------------------------------------------------------
resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name = module.eks.cluster_name

  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"

  role_arn = module.iam.ebs_csi_role_arn
}
