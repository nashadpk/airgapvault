module "aws_demo_k3s" {
  source = "../modules/aws-demo-k3s"

  project_name       = var.project_name
  environment        = var.environment
  aws_region         = var.aws_region
  vpc_id             = data.terraform_remote_state.foundation.outputs.vpc_id
  public_subnet_ids  = data.terraform_remote_state.foundation.outputs.public_subnet_ids
  private_subnet_ids = data.terraform_remote_state.foundation.outputs.private_subnet_ids
  demo_k3s_sg_id     = data.terraform_remote_state.foundation.outputs.demo_k3s_sg_id
  private_db_sg_id   = data.terraform_remote_state.foundation.outputs.private_db_sg_id
  dynamodb_table_arn = data.terraform_remote_state.foundation.outputs.dynamodb_table_arn

  instance_type    = var.instance_type
  enable_rds       = var.enable_rds
  enable_worm_lock = var.enable_worm_lock
}
