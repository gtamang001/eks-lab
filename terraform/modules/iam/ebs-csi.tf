# =============================================================================
# modules/iam/ebs-csi.tf — IAM for the EBS CSI driver
# =============================================================================
# The aws-ebs-csi-driver add-on (installed in modules/eks/addons.tf) creates,
# attaches and deletes EBS disks whenever a Kubernetes PersistentVolumeClaim
# asks for storage (see ../../../kubernetes/storage). This role gives it the
# AWS permissions to do so.
#
# Creates:  role ──► attachment of the AWS-managed AmazonEBSCSIDriverPolicy
#
# Used by: pod-identity.tf (association "ebs_csi"), which gives the role to
#          the driver's "ebs-csi-controller-sa" service account.
# =============================================================================

# -----------------------------------------------------------------------------
# Role assumed by the EBS CSI controller pods through EKS Pod Identity
# ("pods.eks.amazonaws.com"). sts:TagSession is required by Pod Identity.
# Depends on: nothing.
# -----------------------------------------------------------------------------
resource "aws_iam_role" "ebs_csi" {
  name = "${var.project_name}-ebs-csi-role"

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
# Attach the AWS-managed policy that holds all the EC2 volume and snapshot
# permissions the driver needs.
# Depends on: aws_iam_role.ebs_csi.
# -----------------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role = aws_iam_role.ebs_csi.name

  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}
