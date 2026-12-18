output "vpc_id" {
  value = aws_vpc.main.id
}

output "vpc_cidr" {
  value = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  value = { for zone, s in aws_subnet.public : zone => s.id } # map, keyed by zone
}

output "private_subnet_ids" {
  value = { for zone, s in aws_subnet.private : zone => s.id }
}

