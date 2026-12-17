variable "name" {
  type = string # prefix for names, e.g. "shortlink-dev"
}

variable "cluster_name" {
  type = string # ECS cluster name; CI deploys to this
}

variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string) # the load balancer and the tasks both live here
}

variable "domain_name" {
  type = string # the certificate's main name
}

variable "extra_domain_names" {
  type    = list(string)
  default = [] # more names on the same certificate
}

variable "ecr_repository" {
  type    = string
  default = "shortlink"
}

variable "image_tag" {
  type = string # first image only; CI deploys after that
}

variable "desired_count" {
  type    = number
  default = 2
}

variable "cpu" {
  type    = string
  default = "256"
}

variable "memory" {
  type    = string
  default = "512"
}

variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "database_url" {
  type      = string
  sensitive = true
}

variable "db_security_group_id" {
  type = string # the service asks to be let in to the database
}
