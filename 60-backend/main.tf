resource "aws_instance" "backend" {
  ami = data.aws_ami.joindevops.id
  vpc_security_group_ids =[data.aws_ssm_parameter.backend_sg_id.value]
  instance_type = "t3.micro"
  subnet_id = local.private_subnet_id
  associate_public_ip_address = true
  tags = merge(
      var.common_tags,
      {
        Name = "${var.project_name}-${var.environment}-Backend"
      }
  )
}

resource "null_resource" "backend"{
  triggers = {
    instance_id = aws_instance.backend.id
  }
  connection {
    host = aws_instance.backend.private_ip
    type = "ssh"
    user = "ec2-user"
    password = "DevOps321"
    timeout     = "5m"
  }
  provisioner "file" {
    source = "backend.sh"
    destination = "/tmp/backend.sh"
  }
  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/backend.sh",
      "sudo sh /tmp/backend.sh ${var.environment}" 
    ]
  }
}

resource "aws_ec2_instance_state" "backend"{
  instance_id = aws_instance.backend.id
  state = "stopped"
  depends_on = [ null_resource.backend ]
}

resource "aws_ami_from_instance" "backend"{
  name = local.resource_name
  source_instance_id = aws_instance.backend.id
  depends_on = [ aws_ec2_instance_state.backend ]
}

resource "null_resource" "terminate_instance"{
  provisioner "local-exec" {
      command = "aws ec2 terminate-instances --instance-ids ${aws_instance.backend.id}"
    }
  depends_on = [aws_ami_from_instance.backend]
}

resource "aws_lb_target_group" "backend" {
  name     = local.resource_name
  port     = 8080
  protocol = "HTTP"
  vpc_id   = local.vpc_id

  health_check {
    path                = "/health"
    interval            = 10
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    protocol            = "HTTP"
    matcher             = "200-299"
    port = 8080
  }
}

resource "aws_launch_template" "backend" {
  name_prefix   = local.resource_name
  image_id      = aws_ami_from_instance.backend.id
  instance_type = "t3.micro"
  instance_initiated_shutdown_behavior = "terminate"
  update_default_version = true
  vpc_security_group_ids = [local.backend_sg_id]
  tag_specifications {
    resource_type = "instance"
    tags = {
           Name = local.resource_name
      }
  }
}

resource "aws_autoscaling_group" "backend" {
  launch_template {
    id      = aws_launch_template.backend.id
    version = "$Latest"
  }
  name = local.resource_name
  min_size                  = 2
  max_size                  = 10
  desired_capacity          = 2
  vpc_zone_identifier      = local.private_subnet_ids
  health_check_type        = "ELB"
  health_check_grace_period = 60
  target_group_arns = [aws_lb_target_group.backend.arn]

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 90
    }
    triggers = ["launch_template"]
  }

  tag {
    key                 = "Name"
    value               = local.resource_name
    propagate_at_launch = true
  }
  timeouts {
    delete = "5m"
  }
}

resource "aws_lb_listener_rule" "backend" {
  listener_arn = local.app_alb_listener_arn
  priority     = 10
  
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend.arn
  }
  condition {
    host_header {
      values = ["backend.app-${var.environment}.${var.domain_name}"]
    }
  }
}