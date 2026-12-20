# =============================================================================
# modules/network/outputs.tf — Values this module hands back to the caller
# =============================================================================
# The root main.tf reads these as module.network.<output_name>.
# Most importantly, public_subnet_ids is passed into module "eks".
# =============================================================================

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

# Turns the map of subnets (created with for_each) into a plain list of IDs,
# e.g. ["subnet-0abc...", "subnet-0def..."]. Used by the EKS cluster and the
# node group to know where to run.
output "public_subnet_ids" {
  description = "IDs of public subnets"

  value = [
    for subnet in aws_subnet.public : subnet.id
  ]
}

# Map of subnet key → IP range, e.g. { a = "10.20.1.0/24", b = "10.20.2.0/24" }.
output "public_subnet_cidrs" {
  description = "CIDR blocks of public subnets"

  value = {
    for key, subnet in aws_subnet.public :
    key => subnet.cidr_block
  }
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.this.id
}

output "public_route_table_id" {
  description = "ID of the public route table"
  value       = aws_route_table.public.id
}
