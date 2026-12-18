data "aws_caller_identity" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

module "network" {
  source = "./modules/network"

  project_name = var.project_name
  vpc_cidr     = "10.20.0.0/16"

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

module "iam" {
  source = "./modules/iam"

  project_name = var.project_name

  employee_s3_bucket_arn = module.s3.bucket_arn
  employee_s3_object_key = module.s3.object_key
}


module "eks" {
  source = "./modules/eks"

  project_name        = var.project_name
  cluster_role_arn    = module.iam.cluster_role_arn
  subnet_ids          = module.network.public_subnet_ids
  kubernetes_version  = var.kubernetes_version
  public_access_cidrs = var.public_access_cidrs

  node_role_arn  = module.iam.node_role_arn
  instance_types = ["t3.medium"]
  node_disk_size = 20

  min_size     = 1
  max_size     = 2
  desired_size = 1

}

module "ecr" {
  source = "./modules/ecr"

  project_name    = var.project_name
  repository_name = "employee-api"
}

module "s3" {
  source = "./modules/s3"

  bucket_name = "${var.project_name}-${data.aws_caller_identity.current.account_id}-${var.aws_region}"

  force_destroy = true
}