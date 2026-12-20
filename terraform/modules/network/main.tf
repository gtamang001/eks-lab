# =============================================================================
# modules/network/main.tf — The private network (VPC) the cluster lives in
# =============================================================================
# Creates:
#   VPC  ──► public subnets (one per AZ)
#        ──► internet gateway
#        ──► route table ──► route 0.0.0.0/0 to the internet gateway
#                        ──► associated with each public subnet
#
# Result: anything launched in these subnets (EKS worker nodes, load
# balancers) gets a public IP and can reach the internet, and the internet
# can reach the load balancers.
#
# Simplification for a lab: there are no private subnets or NAT gateways
# (NAT gateways cost money per hour). Production clusters usually put worker
# nodes in private subnets.
#
# Inputs come from the root main.tf (module "network").
# =============================================================================

# -----------------------------------------------------------------------------
# VPC (Virtual Private Cloud): your own isolated network inside AWS.
# Depends on: nothing — this is the first network resource created.
# -----------------------------------------------------------------------------
resource "aws_vpc" "this" {
  cidr_block = var.vpc_cidr

  # Both DNS settings must be on for EKS: nodes need to resolve AWS service
  # names, and instances get DNS hostnames like ip-10-20-1-5.ec2.internal.
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# -----------------------------------------------------------------------------
# Public subnets: smaller IP ranges carved out of the VPC, one per AZ.
# `for_each` creates one subnet per entry in var.public_subnets (keys "a" and
# "b"), so this single block creates aws_subnet.public["a"] and ["b"].
# Depends on: aws_vpc.this (via vpc_id).
# -----------------------------------------------------------------------------
resource "aws_subnet" "public" {
  for_each = var.public_subnets

  vpc_id            = aws_vpc.this.id
  availability_zone = each.value.availability_zone

  # cidrsubnet() splits the VPC range into smaller pieces.
  # cidrsubnet("10.20.0.0/16", 8, 1) adds 8 bits to the /16 → a /24, and
  # takes slice number 1 → "10.20.1.0/24" (256 addresses).
  cidr_block = cidrsubnet(
    var.vpc_cidr,
    8,
    each.value.netnum
  )

  # Instances launched here automatically get a public IP address.
  # Required because the worker nodes live in these public subnets.
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-${each.key}"

    # Special Kubernetes tag: tells the AWS Load Balancer Controller that
    # internet-facing load balancers may be placed in this subnet.
    "kubernetes.io/role/elb" = "1"
  }
}

# -----------------------------------------------------------------------------
# Internet gateway: the VPC's "front door" to the public internet.
# Depends on: aws_vpc.this (it is attached to the VPC).
# -----------------------------------------------------------------------------
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# -----------------------------------------------------------------------------
# Route table: a set of rules deciding where network traffic is sent.
# Created empty here; routes are added by aws_route below.
# Depends on: aws_vpc.this.
# -----------------------------------------------------------------------------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# -----------------------------------------------------------------------------
# Default route: "send all traffic not meant for the VPC (0.0.0.0/0) to the
# internet gateway". This is what makes the subnets "public".
# Depends on: aws_route_table.public, aws_internet_gateway.this.
# -----------------------------------------------------------------------------
resource "aws_route" "internet" {
  route_table_id = aws_route_table.public.id

  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

# -----------------------------------------------------------------------------
# Route table associations: attach the public route table to every public
# subnet (one association per subnet, again using for_each).
# Depends on: aws_subnet.public, aws_route_table.public.
# -----------------------------------------------------------------------------
resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}
