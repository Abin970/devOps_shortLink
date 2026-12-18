output "alb_dns_name" {
  value = module.service.alb_dns_name
}

output "certificate_validation_records" {
  value = module.service.certificate_validation_records
}

output "db_instance_id" {
  value = module.database_vm.instance_id
}

output "ecs_cluster_name" {
  value = module.service.cluster_name
}

output "ecs_service_name" {
  value = module.service.service_name
}