# Always the newest Amazon Linux 2023 image, looked up at plan time
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "random_password" "db" {
  length  = 32
  special = false # letters and digits only, so it can't break the shell or a URL
}

resource "aws_instance" "db" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = "t3.micro"
  subnet_id                   = module.network.public_subnet_ids["ap-south-1a"]
  vpc_security_group_ids      = [aws_security_group.db.id]
  iam_instance_profile        = aws_iam_instance_profile.db_vm.name
  associate_public_ip_address = true

  user_data                   = templatefile("${path.module}/db-init.sh.tftpl", { db_password = random_password.db.result })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }
  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "shortlink-dev-db" }

  lifecycle {
    ignore_changes = [ami]
  }

}