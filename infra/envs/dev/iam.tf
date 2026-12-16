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