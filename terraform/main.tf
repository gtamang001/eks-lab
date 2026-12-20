# =============================================================================
# main.tf — Root configuration: wires all the modules together
# =============================================================================
# This is the entry point of the project. It does not create AWS resources
# directly; instead it calls "modules" (reusable folders of Terraform code in
# ./modules/*) and passes values between them.
#
# How the pieces depend on each other (Terraform works out the order itself
# by following these references, e.g. `module.s3.bucket_arn`):
#
#   s3  ──(bucket ARN + object key)──► iam
#   network ──(subnet IDs)──────────────► eks
#   iam ──(cluster role + node role)────► eks
#   eks + iam ──────────────────────────► pod-identity.tf (associations)
#   ecr  (independent: only stores Docker images)
#
# So the creation order is roughly:
#   s3, network, ecr  →  iam  →  eks  →  pod identity associations
# =============================================================================

# -----------------------------------------------------------------------------
# Data sources ("data" blocks) READ existing information from AWS; they never
# create anything.
# -----------------------------------------------------------------------------

# Looks up the AWS account ID of the credentials Terraform is running with.
# Used below to build a globally unique S3 bucket name, and in outputs.tf.
data "aws_caller_identity" "current" {}

# Lists the Availability Zones (AZs) currently available in the region.
# Only used for information in outputs.tf (the subnets below use hard-coded
# AZ names).
data "aws_availability_zones" "available" {
  state = "available"
}

# -----------------------------------------------------------------------------
# Network module (./modules/network)
# Creates: VPC, 2 public subnets, internet gateway, route table + routes.
# Depends on: nothing (only input variables).
# Used by:   module.eks (needs the subnet IDs to place the cluster and nodes).
# -----------------------------------------------------------------------------
module "network" {
  source = "./modules/network"

  project_name = var.project_name

  # The private IP range for the whole VPC (65,536 addresses).
  vpc_cidr = "10.20.0.0/16"

  # One public subnet per Availability Zone. EKS requires subnets in at least
  # two AZs. `netnum` picks which /24 slice of the VPC range each subnet gets:
  #   a → 10.20.1.0/24, b → 10.20.2.0/24
  public_subnets = {
    a = {
      availability_zone = "us-east-2a"
      netnum            = 1
    }

    b = {
      availability_zone = "us-east-2b"
      netnum            = 2
    }
  }
}

# -----------------------------------------------------------------------------
# IAM module (./modules/iam)
# Creates: IAM roles + policies for the EKS control plane, the worker nodes,
#          the AWS Load Balancer Controller, the EBS CSI driver and the
#          employee-api application.
# Depends on: module.s3 — the employee-api role is only allowed to read the
#             one S3 object created there, so it needs the bucket ARN and key.
# Used by:   module.eks (cluster + node roles) and pod-identity.tf (app roles).
# -----------------------------------------------------------------------------
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name

  employee_s3_bucket_arn = module.s3.bucket_arn
  employee_s3_object_key = module.s3.object_key
}

# -----------------------------------------------------------------------------
# EKS module (./modules/eks)
# Creates: the EKS cluster (Kubernetes control plane), a managed node group
#          (EC2 worker machines) and the EKS add-ons (networking, DNS, etc.).
# Depends on:
#   - module.network → subnet IDs where the cluster and nodes are placed
#   - module.iam     → IAM role the control plane uses (cluster_role_arn)
#                      and IAM role the worker nodes use (node_role_arn)
# Used by:   pod-identity.tf and outputs.tf.
# This is the slowest part of `terraform apply` (around 10–15 minutes).
# -----------------------------------------------------------------------------
module "eks" {
  source = "./modules/eks"

  project_name        = var.project_name
  cluster_role_arn    = module.iam.cluster_role_arn
  subnet_ids          = module.network.public_subnet_ids
  kubernetes_version  = var.kubernetes_version
  public_access_cidrs = var.public_access_cidrs

  # Worker node settings: role, EC2 size and root disk size in GiB.
  node_role_arn  = module.iam.node_role_arn
  instance_types = ["t3.medium"]
  node_disk_size = 20

  # How many worker nodes to run. The node group can scale between
  # min_size and max_size; desired_size is how many it starts with.
  min_size     = 1
  max_size     = 2
  desired_size = 1

}

# -----------------------------------------------------------------------------
# ECR module (./modules/ecr)
# Creates: a private Docker image repository named "eks-lab/employee-api",
#          where the application image (../application) is pushed.
# Depends on: nothing. The worker nodes pull from it using the
#             AmazonEC2ContainerRegistryPullOnly permission on the node role.
# -----------------------------------------------------------------------------
module "ecr" {
  source = "./modules/ecr"

  project_name    = var.project_name
  repository_name = "employee-api"
}

# -----------------------------------------------------------------------------
# S3 module (./modules/s3)
# Creates: a private, encrypted S3 bucket and uploads employees.json into it.
#          The employee-api application reads this file at runtime.
# Depends on: data.aws_caller_identity.current (account ID for the name).
# Used by:   module.iam (to scope the employee-api read permission).
# -----------------------------------------------------------------------------
module "s3" {
  source = "./modules/s3"

  # S3 bucket names must be unique across ALL AWS accounts worldwide, so the
  # account ID and region are added, e.g. "eks-lab-123456789012-us-east-2".
  bucket_name = "${var.project_name}-${data.aws_caller_identity.current.account_id}-${var.aws_region}"

  # Allows `terraform destroy` to delete the bucket even if it still contains
  # objects. Convenient for a lab; usually false in production.
  force_destroy = true
}
