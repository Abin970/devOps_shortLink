resource "aws_security_group" "tasks" {
  name        = "shortlink-dev_task"
  description = "Fargate"
  vpc_id      = aws_vpc.main.id
}

resource "aws_security_group" "db" {
  name        = "shortlink-dev-db"
  description = "Postgres VM"
  vpc_id      = aws_vpc.main.id
}

# Postgres accepts connections only from members of the tasks group

resource "aws_vpc_security_group_ingress_rule" "db_from_tasks" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.tasks.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

# OpenTofu removes AWS's default "allow all out", so write it back
resource "aws_vpc_security_group_egress_rule" "db_all_out" {
  security_group_id = aws_security_group.db.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_egress_rule" "tasks_all_out" {
  security_group_id = aws_security_group.tasks.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}