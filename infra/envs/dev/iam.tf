resource "aws_iam_role" "db_vm" {
  name = "shortlink-dev-db-vm"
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
  name = "shortlink-dev-db-vm"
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
        Resource = "arn:aws:s3:::shortlink-db-backups-342542/db/*"
      },
      {
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = "arn:aws:s3:::shortlink-db-backups-342542"
        Condition = { StringLike = { "s3:prefix" = ["db/*"] } }
      },
    ]
  })
}