# Strictly PROVISIONED 5/5 (stays inside AWS Always Free 25 RCU / 25 WCU / 25 GB)
resource "aws_dynamodb_table" "audit" {
  name           = "${var.project_name}-dr-audit"
  billing_mode   = "PROVISIONED"
  read_capacity  = 5
  write_capacity = 5
  hash_key       = "pk"
  range_key      = "sk"

  attribute {
    name = "pk"
    type = "S"
  }

  attribute {
    name = "sk"
    type = "S"
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = false
  }

  tags = {
    Name = "${var.project_name}-dr-audit"
  }
}

resource "aws_sns_topic" "hygiene_alerts" {
  name = "${var.project_name}-hygiene-alerts"

  tags = {
    Name = "${var.project_name}-hygiene-alerts"
  }
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.hygiene_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_log_group" "janitor" {
  name              = "/aws/lambda/${var.project_name}-hygiene-janitor"
  retention_in_days = 7

  tags = {
    Name = "${var.project_name}-hygiene-janitor-logs"
  }
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "janitor" {
  name               = "${var.project_name}-hygiene-janitor-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

data "aws_iam_policy_document" "janitor_policy" {
  statement {
    sid    = "EC2ReadOnlyHygieneScan"
    effect = "Allow"
    actions = [
      "ec2:DescribeVolumes",
      "ec2:DescribeAddresses",
      "ec2:DescribeSnapshots"
    ]
    resources = ["*"]
  }

  statement {
    sid       = "WriteScanToDynamoDB"
    effect    = "Allow"
    actions   = ["dynamodb:PutItem"]
    resources = [aws_dynamodb_table.audit.arn]
  }

  statement {
    sid       = "PublishHygieneAlerts"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.hygiene_alerts.arn]
  }

  statement {
    sid    = "WriteLambdaLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["${aws_cloudwatch_log_group.janitor.arn}:*"]
  }
}

resource "aws_iam_role_policy" "janitor" {
  name   = "${var.project_name}-hygiene-janitor-policy"
  role   = aws_iam_role.janitor.id
  policy = data.aws_iam_policy_document.janitor_policy.json
}

data "archive_file" "janitor_zip" {
  type        = "zip"
  source_file = var.lambda_source_path
  output_path = "${path.root}/.terraform/lambda_janitor.zip"
}

resource "aws_lambda_function" "janitor" {
  function_name    = "${var.project_name}-hygiene-janitor"
  description      = "Scans ap-south-1 for unattached EBS volumes, unassociated EIPs, and stale snapshots"
  role             = aws_iam_role.janitor.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  memory_size      = 128
  timeout          = 30
  filename         = data.archive_file.janitor_zip.output_path
  source_code_hash = data.archive_file.janitor_zip.output_base64sha256

  environment {
    variables = {
      DYNAMODB_TABLE_NAME = aws_dynamodb_table.audit.name
      SNS_TOPIC_ARN       = aws_sns_topic.hygiene_alerts.arn
      STALE_SNAPSHOT_DAYS = tostring(var.stale_snapshot_days)
    }
  }

  depends_on = [aws_cloudwatch_log_group.janitor]

  tags = {
    Name = "${var.project_name}-hygiene-janitor"
  }
}

resource "aws_cloudwatch_event_rule" "daily_scan" {
  name                = "${var.project_name}-daily-hygiene-scan"
  description         = "Triggers AirGapVault cost hygiene janitor daily at 00:30 IST"
  schedule_expression = var.schedule_expression

  tags = {
    Name = "${var.project_name}-daily-hygiene-scan"
  }
}

resource "aws_cloudwatch_event_target" "janitor" {
  rule      = aws_cloudwatch_event_rule.daily_scan.name
  target_id = "airgapvault-hygiene-janitor"
  arn       = aws_lambda_function.janitor.arn
}

resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.janitor.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.daily_scan.arn
}

# ==============================================================================
# Cross-Cloud Read-Only Audit Bridge (Phase 2 — Option A, $0.00 Always Free)
# Lets Azure Container Apps read sanitized DynamoDB records with 0 AWS keys.
# ==============================================================================

resource "aws_cloudwatch_log_group" "audit_reader" {
  name              = "/aws/lambda/${var.project_name}-audit-reader"
  retention_in_days = 7

  tags = {
    Name = "${var.project_name}-audit-reader-logs"
  }
}

resource "aws_iam_role" "audit_reader" {
  name               = "${var.project_name}-audit-reader-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

data "aws_iam_policy_document" "audit_reader_policy" {
  statement {
    sid    = "ReadOnlyAuditTable"
    effect = "Allow"
    actions = [
      "dynamodb:Scan",
      "dynamodb:Query"
    ]
    resources = [aws_dynamodb_table.audit.arn]
  }

  statement {
    sid    = "WriteAuditReaderLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["${aws_cloudwatch_log_group.audit_reader.arn}:*"]
  }
}

resource "aws_iam_role_policy" "audit_reader" {
  name   = "${var.project_name}-audit-reader-policy"
  role   = aws_iam_role.audit_reader.id
  policy = data.aws_iam_policy_document.audit_reader_policy.json
}

data "archive_file" "audit_reader_zip" {
  type        = "zip"
  source_file = var.audit_reader_source_path
  output_path = "${path.root}/.terraform/lambda_audit_reader.zip"
}

resource "aws_lambda_function" "audit_reader" {
  function_name    = "${var.project_name}-audit-reader"
  description      = "Read-only HTTPS bridge exposing sanitized DynamoDB DR & hygiene records to Azure UI"
  role             = aws_iam_role.audit_reader.arn
  handler          = "audit_reader.lambda_handler"
  runtime          = "python3.12"
  memory_size      = 128
  timeout          = 10
  filename         = data.archive_file.audit_reader_zip.output_path
  source_code_hash = data.archive_file.audit_reader_zip.output_base64sha256

  environment {
    variables = {
      DYNAMODB_TABLE_NAME = aws_dynamodb_table.audit.name
      AUDIT_API_TOKEN     = var.audit_api_token
    }
  }

  depends_on = [aws_cloudwatch_log_group.audit_reader]

  tags = {
    Name = "${var.project_name}-audit-reader"
  }
}

resource "aws_lambda_function_url" "audit_reader" {
  function_name      = aws_lambda_function.audit_reader.function_name
  authorization_type = "NONE"
}

resource "aws_lambda_permission" "audit_reader_public_invoke" {
  statement_id  = "FunctionURLInvokeAllowPublicAccess"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.audit_reader.function_name
  principal     = "*"
}