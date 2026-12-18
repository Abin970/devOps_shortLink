resource "aws_security_group" "db" {
  name        = "${var.name}-db"
  description = "Postgres VM" # must stay exactly this: a changed description forces replacement
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "db_all_out" {
  security_group_id = aws_security_group.db.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}




resource "aws_iam_role" "db_vm" {
  name = "${var.name}-db-vm"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "db_vm_ssm" {
  role       = aws_iam_role.db_vm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# An EC2 instance can't hold a role directly. It holds an instance profile that wraps one.

resource "aws_iam_instance_profile" "db_vm" {
  name = "${var.name}-db-vm"
  role = aws_iam_role.db_vm.name
}

resource "aws_iam_role_policy" "db_vm_backup_read" {
  name = "read-db-backups"
  role = aws_iam_role.db_vm.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:GetObject"
        Resource = "arn:aws:s3:::${var.backup_bucket}/db/*"
      },
      {
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = "arn:aws:s3:::${var.backup_bucket}"
        Condition = { StringLike = { "s3:prefix" = ["db/*"] } }
      },
    ]
  })
}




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
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.db.id]
  iam_instance_profile        = aws_iam_instance_profile.db_vm.name
  associate_public_ip_address = true

  user_data                   = templatefile("${path.module}/db-init.sh.tftpl", { 
                                db_password = random_password.db.result
                                client_cidr = var.client_cidr
                               })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }
  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.name}-db" }

  lifecycle {
    ignore_changes = [ami]
  }

}