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
  value = module.service.certificate_validation_records
}

output "alb_dns_name" {
  value = module.service.alb_dns_name
}

output "ecs_cluster_name" {
  value = module.service.cluster_name
}

output "ecs_service_name" {
  value = module.service.service_name
}

output "ecs_task_family" {
  value = module.service.task_family
}
