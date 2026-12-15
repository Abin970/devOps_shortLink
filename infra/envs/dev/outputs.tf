#hcl
output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = [for s in aws_subnet.public : s.id]
}

output "private_subnet_ids" {
  value = [for s in aws_subnet.private : s.id]
}

output "db_instance_id" {
  value = aws_instance.db.id
}
output "db_private_ip" {
  value = aws_instance.db.private_ip
}