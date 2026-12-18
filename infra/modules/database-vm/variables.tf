variable "name" {
  type = string # prefix for every Name tag, e.g. "shortlink-dev"
}

variable "vpc_id" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "backup_bucket" {
  type = string # bucket the VM may read dumps from
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "client_cidr" {
  type    = string
}