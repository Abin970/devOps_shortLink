variable "name" {
  type = string # prefix for every Name tag, e.g. "shortlink-dev"
}

variable "vpc_cidr" {
  type = string
}

variable "public_subnets" {
  type = map(string) # zone => address range
}

variable "private_subnets" {
  type = map(string)
}
