output "vpc_id" {
  value       = aws_vpc.this.id
  description = "VPC ID."
}

output "vpc_cidr" {
  value       = aws_vpc.this.cidr_block
  description = "VPC CIDR block."
}

output "public_subnet_ids" {
  value       = aws_subnet.public[*].id
  description = "IDs of the 2 public subnets."
}

output "private_subnet_ids" {
  value       = aws_subnet.private[*].id
  description = "IDs of the 2 private subnets."
}

output "s3_vpc_endpoint_id" {
  value       = aws_vpc_endpoint.s3_gateway.id
  description = "Free S3 Gateway VPC Endpoint ID."
}

output "demo_k3s_sg_id" {
  value       = aws_security_group.demo_k3s.id
  description = "Baseline security group ID for Layer 2 k3s node."
}

output "private_db_sg_id" {
  value       = aws_security_group.private_db.id
  description = "Baseline security group ID for optional Layer 2 RDS instance."
}
