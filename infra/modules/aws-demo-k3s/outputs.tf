output "instance_id" {
  value       = aws_instance.k3s_node.id
  description = "Ephemeral Layer 2 k3s EC2 instance ID."
}

output "public_ip" {
  value       = aws_instance.k3s_node.public_ip
  description = "Ephemeral auto-assigned public IPv4 (not an Elastic IP; released on destroy)."
}

output "s3_bucket_name" {
  value       = aws_s3_bucket.demo_backups.bucket
  description = "Ephemeral S3 Object Lock bucket name (Governance mode)."
}

output "s3_bucket_arn" {
  value       = aws_s3_bucket.demo_backups.arn
  description = "Ephemeral S3 Object Lock bucket ARN."
}

output "iam_role_arn" {
  value       = aws_iam_role.k3s_node.arn
  description = "Least-privilege IAM role ARN attached to the k3s EC2 instance."
}

output "ssm_connect_command" {
  value       = "aws ssm start-session --target ${aws_instance.k3s_node.id} --region ${var.aws_region}"
  description = "Zero-SSH AWS SSM Session Manager command to access the k3s node."
}

output "rds_endpoint" {
  value       = var.enable_rds ? aws_db_instance.demo[0].address : null
  description = "Optional private RDS PostgreSQL endpoint (null when using containerized Postgres)."
}
