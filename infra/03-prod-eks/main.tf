# ==============================================================================
# AirGapVault v2 — Layer 3 Production EKS Benchmark (CI & Infracost ONLY)
# This stack is NEVER applied to AWS ($0.00/mo actual spend). It exists to
# benchmark production Multi-AZ EKS + RDS + NAT + ALB + KMS + WORM cost vs.
# Layer 2 ephemeral k3s demo (~$0.05/demo, $0.00 idle).
# ==============================================================================

module "aws_prod_eks" {
  source = "../modules/aws-prod-eks"

  project_name             = var.project_name
  environment              = var.environment
  aws_region               = var.aws_region
  vpc_id                   = var.vpc_id
  public_subnet_ids        = var.public_subnet_ids
  private_subnet_ids       = var.private_subnet_ids
  dynamodb_audit_table_arn = var.dynamodb_audit_table_arn
  eks_cluster_version      = var.eks_cluster_version
  node_instance_types      = var.node_instance_types
  node_desired_size        = var.node_desired_size
  rds_instance_class       = var.rds_instance_class
  enable_worm_lock         = var.enable_worm_lock
  worm_retention_days      = var.worm_retention_days
}
