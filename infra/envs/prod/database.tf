module "database_vm" {
  source        = "../../modules/database-vm"
  name          = "shortlink-prod"
  vpc_id        = module.network.vpc_id
  subnet_id     = module.network.public_subnet_ids["ap-south-1a"]
  backup_bucket = "shortlink-db-backups-342542"
  client_cidr   = module.network.vpc_cidr
}