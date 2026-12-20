output "dynamodb_table_name" {
  value       = aws_dynamodb_table.audit.name
  description = "Provisioned 5/5 DynamoDB table name for DR and hygiene records."
}

output "dynamodb_table_arn" {
  value       = aws_dynamodb_table.audit.arn
  description = "DynamoDB table ARN."
}

output "sns_topic_arn" {
  value       = aws_sns_topic.hygiene_alerts.arn
  description = "SNS topic ARN for hygiene alerts."
}

output "lambda_function_name" {
  value       = aws_lambda_function.janitor.function_name
  description = "Lambda hygiene janitor function name."
}

output "lambda_function_arn" {
  value       = aws_lambda_function.janitor.arn
  description = "Lambda hygiene janitor function ARN."
}

output "audit_reader_function_name" {
  value       = aws_lambda_function.audit_reader.function_name
  description = "Read-only cross-cloud audit reader Lambda function name."
}

output "audit_reader_url" {
  value       = aws_lambda_function_url.audit_reader.function_url
  description = "HTTPS Lambda Function URL for reading sanitized DynamoDB audit history."
}