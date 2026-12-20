locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# ------------------------------------------------------------------------------
# Ephemeral S3 Object Lock Bucket (Governance mode by default, AES256, no KMS CMK)
# ------------------------------------------------------------------------------
resource "aws_s3_bucket" "demo_backups" {
  bucket              = "${local.name_prefix}-backups-${random_id.bucket_suffix.hex}"
  object_lock_enabled = true
  force_destroy       = true

  tags = {
    Name = "${local.name_prefix}-backups"
  }
}

resource "aws_s3_bucket_public_access_block" "demo_backups" {
  bucket                  = aws_s3_bucket.demo_backups.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "demo_backups" {
  bucket = aws_s3_bucket.demo_backups.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "demo_backups" {
  bucket = aws_s3_bucket.demo_backups.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_object_lock_configuration" "demo_backups" {
  bucket = aws_s3_bucket.demo_backups.id

  rule {
    default_retention {
      mode = var.enable_worm_lock ? "COMPLIANCE" : "GOVERNANCE"
      days = var.s3_retention_days
    }
  }

  depends_on = [aws_s3_bucket_versioning.demo_backups]
}

resource "aws_s3_bucket_policy" "demo_backups_tls" {
  bucket = aws_s3_bucket.demo_backups.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.demo_backups.arn,
          "${aws_s3_bucket.demo_backups.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# ------------------------------------------------------------------------------
# Least-Privilege IAM Role & Instance Profile for Ephemeral k3s Node
# ------------------------------------------------------------------------------
resource "aws_iam_role" "k3s_node" {
  name = "${local.name_prefix}-k3s-node-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.k3s_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "demo_workload" {
  name = "${local.name_prefix}-k3s-workload-policy"
  role = aws_iam_role.k3s_node.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DemoS3BackupBucketAccess"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = aws_s3_bucket.demo_backups.arn
      },
      {
        Sid    = "DemoS3BackupObjectsAccess"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = "${aws_s3_bucket.demo_backups.arn}/*"
      },
      {
        Sid    = "FoundationDynamoDBAuditWrite"
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem"
        ]
        Resource = var.dynamodb_table_arn
      }
    ]
  })
}

resource "aws_iam_instance_profile" "k3s_node" {
  name = "${local.name_prefix}-k3s-node-profile"
  role = aws_iam_role.k3s_node.name
}

# ------------------------------------------------------------------------------
# IMDSv2-Hardened Ephemeral EC2 Running k3s + Helm (No Elastic IP, No SSH Port)
# ------------------------------------------------------------------------------
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

resource "aws_instance" "k3s_node" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = var.public_subnet_ids[0]
  vpc_security_group_ids      = [var.demo_k3s_sg_id]
  iam_instance_profile        = aws_iam_instance_profile.k3s_node.name
  associate_public_ip_address = true
  monitoring                  = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    encrypted             = true
    delete_on_termination = true
  }

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    aws_region = var.aws_region
  })
  user_data_replace_on_change = true

  tags = {
    Name = "${local.name_prefix}-k3s-node"
  }
}

# ------------------------------------------------------------------------------
# Optional Private PostgreSQL RDS (Disabled by Default: enable_rds = false)
# ------------------------------------------------------------------------------
resource "aws_db_subnet_group" "demo" {
  count      = var.enable_rds ? 1 : 0
  name       = "${local.name_prefix}-rds-subnets"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${local.name_prefix}-rds-subnets"
  }
}

resource "random_password" "rds_password" {
  count   = var.enable_rds ? 1 : 0
  length  = 24
  special = false
}

resource "aws_db_instance" "demo" {
  count                  = var.enable_rds ? 1 : 0
  identifier             = "${local.name_prefix}-postgres"
  engine                 = "postgres"
  engine_version         = "16.4"
  instance_class         = "db.t4g.micro"
  allocated_storage      = 20
  storage_type           = "gp3"
  storage_encrypted      = true
  db_name                = "airgapdemo"
  username               = "airgapadmin"
  password               = random_password.rds_password[0].result
  db_subnet_group_name   = aws_db_subnet_group.demo[0].name
  vpc_security_group_ids = [var.private_db_sg_id]
  publicly_accessible    = false
  multi_az               = false
  skip_final_snapshot    = true
  deletion_protection    = false

  tags = {
    Name = "${local.name_prefix}-postgres"
  }
}
