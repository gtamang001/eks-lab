resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.project_name}-workers"

  node_role_arn = var.node_role_arn
  subnet_ids    = var.subnet_ids

  version        = var.kubernetes_version
  instance_types = var.instance_types
  capacity_type  = "ON_DEMAND"
  ami_type       = "AL2023_x86_64_STANDARD"

  disk_size = var.node_disk_size

  scaling_config {
    min_size     = var.min_size
    max_size     = var.max_size
    desired_size = var.desired_size
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    environment = "lab"
    workload    = "general"
  }

  tags = {
    Name = "${var.project_name}-workers"
  }
}