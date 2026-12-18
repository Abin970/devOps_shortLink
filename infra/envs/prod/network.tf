module "network" {
  source          = "../../modules/network"
  name            = "shortlink-prod"
  vpc_cidr        = "10.1.0.0/16"
  public_subnets  = { "ap-south-1a" = "10.1.1.0/24", "ap-south-1b" = "10.1.2.0/24" }
  private_subnets = { "ap-south-1a" = "10.1.11.0/24", "ap-south-1b" = "10.1.12.0/24" }
}