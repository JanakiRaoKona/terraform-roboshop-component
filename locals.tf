locals {
  ami_id                    = data.aws_ami.join_devops.id
  sg_id                     = data.aws_ssm_parameter.sg_id.value
  vpc_id                    = data.aws_ssm_parameter.vpc_id.value
  private_subnet_id         = split(",", data.aws_ssm_parameter.private_subnet_ids.value)[0]
  private_subnet_ids        = split(",", data.aws_ssm_parameter.private_subnet_ids.value)
  backend_alb_listener_arn  = data.aws_ssm_parameter.backend_alb_listener_arn.value
  frontend_alb_listener_arn = data.aws_ssm_parameter.frontend_alb_listener_arn.value
  alb_listener_arn          = var.component == "frontend" ? local.frontend_alb_listener_arn : local.backend_alb_listener_arn
  host_header               = var.component == "frontend" ? "${var.project}-${var.environment}.${var.domain_name}" : "${var.component}.backend-alb-${var.environment}.${var.domain_name}"

  comman_name = "${var.project}-${var.environment}"
  comman_tags = {
    Project     = var.project
    Environment = var.environment
    Terraform   = true


  }

}


