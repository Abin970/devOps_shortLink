variable "domain_name" {
  type    = string
  default = "short.abinjohn.com"
}

variable "image_tag" {
  type = string # no default on purpose: you must say which image prod starts with
}

variable "desired_count" {
  type    = number
  default = 3
}

variable "task_cpu" {
  type    = string
  default = "512"
}

variable "task_memory" {
  type    = string
  default = "1024"
}