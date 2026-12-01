resource "aws_instance" "main" {
  ami                    = local.ami_id
  instance_type          = "t3.micro"
  subnet_id              = local.private_subnet_id
  vpc_security_group_ids = [local.sg_id]
  tags = merge(
    local.comman_tags,
    { Name = "${var.project}-${var.environment}-${var.component}" }
  )

}
resource "terraform_data" "main" {
  # Re-run whenever the instance changes
  triggers_replace = [
    aws_instance.main.id
  ]
  connection {
    type     = "ssh"
    user     = "ec2-user"
    password = "DevOps321"
    host     = aws_instance.main.private_ip
  }
  provisioner "file" {
    source      = "${path.module}/bootstrap.sh"
    destination = "/tmp/bootstrap.sh"
  }
  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/bootstrap.sh",
      "sudo sh /tmp/bootstrap.sh ${var.component} ${var.environment} ${var.app_version}"
    ]
  }
}
resource "aws_ec2_instance_state" "main" {
  instance_id = aws_instance.main.id
  state       = "stopped"
  depends_on  = [terraform_data.main]
}
resource "aws_ami_from_instance" "main" {
  name               = "${var.project}-${var.environment}-${var.component}-${var.app_version}-${aws_instance.main.id}" # roboshop-dev-catalogue-v4-instance_id
  source_instance_id = aws_instance.main.id
  depends_on         = [aws_ec2_instance_state.main]
  tags = merge(
    local.comman_tags,
    { Name = "${var.project}-${var.environment}-${var.component}-${var.app_version}-${aws_instance.main.id}" }
  )
}

resource "aws_launch_template" "main" {
  name = "${var.project}-${var.environment}-${var.component}"

  image_id = aws_ami_from_instance.main.id

  instance_initiated_shutdown_behavior = "terminate"
  update_default_version               = true
  instance_type                        = "t3.micro"

  vpc_security_group_ids = [local.sg_id]

  tag_specifications {
    resource_type = "instance"
    tags = merge(
      local.comman_tags,
      { Name = "${var.project}-${var.environment}-${var.component}" }
    )

  }

  tag_specifications {
    resource_type = "volume"
    tags = merge(
      local.comman_tags,
      { Name = "${var.project}-${var.environment}-${var.component}" }
    )

  }

}
resource "aws_lb_target_group" "main" {
  name                 = "${var.project}-${var.environment}-${var.component}"
  port                 = var.component == "frontend" ? 80 : 8080
  protocol             = "HTTP"
  vpc_id               = local.vpc_id
  deregistration_delay = 10
  health_check {
    healthy_threshold   = 2
    interval            = 10
    unhealthy_threshold = 2
    matcher             = "200-299"
    path                = var.component == "frontend" ? "/" : "/health"
    port                = var.component == "frontend" ? 80 : 8080
    protocol            = "HTTP"
    timeout             = 5
  }

}
resource "aws_autoscaling_group" "main" {
  name                      = "${local.comman_name}-${var.component}"
  max_size                  = 5   # Auto scaling can create max upto 5 instances 
  min_size                  = 1   # all the time atleast maintain 1 
  health_check_grace_period = 120 # 120 sec , auto scaling dont do the health checks 
  health_check_type         = "ELB"
  desired_capacity          = 2 # desired capacity 
  force_delete              = true

  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }
  vpc_zone_identifier = local.private_subnet_ids
  target_group_arns   = [aws_lb_target_group.main.arn]

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
    triggers = ["launch_template"]
  }

  dynamic "tag" {
    for_each = merge(local.comman_tags,
      {
        Name = "${local.comman_name}-${var.component}"
    })
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }

  }
  timeouts {
    delete = "15m"
  }
}

resource "aws_autoscaling_policy" "main" {
  name                   = "${local.comman_name}-${var.component}"
  autoscaling_group_name = aws_autoscaling_group.main.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 75.0
  }

}

resource "aws_lb_listener_rule" "main" {
  listener_arn = local.alb_listener_arn
  priority     = var.rule_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }

  condition {
    host_header {
      values = [local.host_header]
    }
  }
}

resource "terraform_data" "main_delete" {
  # Re-run whenever the instance changes
  depends_on = [aws_autoscaling_policy.main]
  triggers_replace = [
    aws_instance.main.id
  ]


  provisioner "local-exec" {
    command = "aws ec2 terminate-instances --instance-ids ${aws_instance.main.id}"
  }
}
