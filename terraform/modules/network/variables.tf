# =============================================================================
# modules/network/variables.tf — Inputs to the network module
# =============================================================================
# A module's variables are its "parameters". Their values are passed in from
# the root main.tf (module "network" { ... }).
# =============================================================================

# Prefix for the Name tag of every network resource, e.g. "eks-lab-vpc".
variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

# The IP range of the whole VPC, e.g. "10.20.0.0/16".
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

# A map of subnets to create. Each key (e.g. "a") becomes one subnet; the value
# says which Availability Zone it goes in and which /24 slice of the VPC range
# it gets (netnum). See aws_subnet.public in main.tf.
variable "public_subnets" {
  description = "Public subnet configuration"

  type = map(object({
    availability_zone = string
    netnum            = number
  }))
}
