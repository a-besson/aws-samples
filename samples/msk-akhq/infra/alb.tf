# The AKHQ UI of this sample is reachable over HTTPS (443) from the internet: restrict the ingress CIDR of the load
# balancer security group before any real use.
#trivy:ignore:AWS-0053:exp:2027-01-31
resource "aws_alb" "main" {
  name            = "lb"
  subnets         = local.states.vpc.subnets_public_ids
  security_groups = [aws_security_group.lb.id]

  # kics-scan ignore-line
  enable_deletion_protection = false

  drop_invalid_header_fields = true

  tags = local.tags
}

resource "aws_alb_target_group" "app" {
  name = "lb-target-group"
  port = local.app_port
  # AKHQ serves plain HTTP: TLS ends at the HTTPS listener, the ALB reaches the task over HTTP inside the VPC
  protocol    = "HTTP"
  vpc_id      = local.states.vpc.vpc_id
  target_type = "ip"

  # AKHQ redirects "/" to "/ui" (307): probe the page that answers 200 without authentication
  health_check {
    healthy_threshold   = "3"
    interval            = "30"
    protocol            = "HTTP"
    matcher             = "200"
    timeout             = "3"
    path                = "/ui"
    unhealthy_threshold = "2"
  }
  tags = local.tags
}

# Redirect all traffic from the ALB to the target group
resource "aws_alb_listener" "front_end" {
  load_balancer_arn = aws_alb.main.id
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.acm_certificate_arn

  default_action {
    target_group_arn = aws_alb_target_group.app.id
    type             = "forward"
  }
  tags = local.tags
}
