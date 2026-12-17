
output "private_ip" {
  value = aws_instance.db.private_ip
}

output "instance_id" {
  value = aws_instance.db.id
}

output "security_group_id" {
  value = aws_security_group.db.id
}

output "password" {
  value     = random_password.db.result
  sensitive = true
}