output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "IDs of public subnets"

  value = [
    for subnet in aws_subnet.public : subnet.id
  ]
}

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