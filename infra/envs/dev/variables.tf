variable "domain_name" {
  type    = string
  default = "dev.short.abinjohn.com"
}

variable "image_tag" {
  type    = string
  default = "0bee42e61ff34ecb5efab54b1c5622f87aef9177" # first image only; CI deploys after that
}

variable "desired_count" {
  type    = number
  default = 2
}