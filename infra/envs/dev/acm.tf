resource "aws_acm_certificate" "dev" {
  domain_name               = var.domain_name
  subject_alternative_names = ["short.abinjohn.com"]
  validation_method         = "DNS"
  lifecycle {
    create_before_destroy = true # a replacement certificate exists before the old one is removed
  }
}