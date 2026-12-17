module "service" {
  source = "../../modules/service"

  name               = "shortlink-dev"
  cluster_name       = "shortlink"
  vpc_id             = module.network.vpc_id
  public_subnet_ids  = values(module.network.public_subnet_ids)
  domain_name        = var.domain_name
  extra_domain_names = ["short.abinjohn.com"]
  image_tag          = var.image_tag
  desired_count      = var.desired_count

  database_url         = "postgresql://shortlink:${module.database_vm.password}@${module.database_vm.private_ip}:5432/shortlink"
  db_security_group_id = module.database_vm.security_group_id
}
