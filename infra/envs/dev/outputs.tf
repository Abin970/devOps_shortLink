#hcl
output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = [for s in aws_subnet.public : s.id]
}

output "private_subnet_ids" {
  value = [for s in aws_subnet.private : s.id]
}

output "db_instance_id" {
  value = aws_instance.db.id
}
output "db_private_ip" {
  value = aws_instance.db.private_ip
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