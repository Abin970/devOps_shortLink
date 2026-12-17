
output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = values(module.network.public_subnet_ids)
}

output "private_subnet_ids" {
  value = values(module.network.private_subnet_ids)
}

output "db_instance_id" {
  value = module.database_vm.instance_id
}
output "db_private_ip" {
  value = module.database_vm.private_ip
}

output "certificate_validation_records" {
  value = {
    for dvo in aws_acm_certificate.dev.domain_validation_options : dvo.domain_name => {
      name  = dvo.resource_record_name
      type  = dvo.resource_record_type
      value = dvo.resource_record_value
    }
  }
}

output "alb_dns_name" {
  value = aws_lb.main.dns_name
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.main.name
}
output "ecs_service_name" {
  value = aws_ecs_service.app.name
}
output "ecs_task_family" {
  value = aws_ecs_task_definition.app.family
}