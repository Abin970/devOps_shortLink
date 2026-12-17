moved {
  from = aws_security_group.tasks
  to   = module.service.aws_security_group.tasks
}
moved {
  from = aws_security_group.alb
  to   = module.service.aws_security_group.alb
}
moved {
  from = aws_vpc_security_group_ingress_rule.alb_http
  to   = module.service.aws_vpc_security_group_ingress_rule.alb_http
}
moved {
  from = aws_vpc_security_group_ingress_rule.alb_https
  to   = module.service.aws_vpc_security_group_ingress_rule.alb_https
}
moved {
  from = aws_vpc_security_group_egress_rule.alb_to_tasks
  to   = module.service.aws_vpc_security_group_egress_rule.alb_to_tasks
}
moved {
  from = aws_vpc_security_group_ingress_rule.tasks_from_alb
  to   = module.service.aws_vpc_security_group_ingress_rule.tasks_from_alb
}
moved {
  from = aws_vpc_security_group_egress_rule.tasks_all_out
  to   = module.service.aws_vpc_security_group_egress_rule.tasks_all_out
}
moved {
  from = aws_vpc_security_group_ingress_rule.db_from_tasks
  to   = module.service.aws_vpc_security_group_ingress_rule.db_from_tasks
}
moved {
  from = aws_acm_certificate.dev
  to   = module.service.aws_acm_certificate.main
}
moved {
  from = aws_acm_certificate_validation.dev
  to   = module.service.aws_acm_certificate_validation.main
}
moved {
  from = aws_lb.main
  to   = module.service.aws_lb.main
}
moved {
  from = aws_lb_target_group.tasks
  to   = module.service.aws_lb_target_group.tasks
}
moved {
  from = aws_lb_listener.https
  to   = module.service.aws_lb_listener.https
}
moved {
  from = aws_lb_listener.http
  to   = module.service.aws_lb_listener.http
}
moved {
  from = aws_ecs_cluster.main
  to   = module.service.aws_ecs_cluster.main
}
moved {
  from = aws_cloudwatch_log_group.app
  to   = module.service.aws_cloudwatch_log_group.app
}
moved {
  from = aws_iam_role.task_execution
  to   = module.service.aws_iam_role.task_execution
}
moved {
  from = aws_iam_role_policy_attachment.task_execution
  to   = module.service.aws_iam_role_policy_attachment.task_execution
}
moved {
  from = aws_ecs_task_definition.app
  to   = module.service.aws_ecs_task_definition.app
}
moved {
  from = aws_ecs_service.app
  to   = module.service.aws_ecs_service.app
}
