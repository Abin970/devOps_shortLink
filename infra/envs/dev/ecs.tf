data "aws_ecr_repository" "app" { # reads the repo the shared config owns
  name = "shortlink"
}

resource "aws_ecs_cluster" "main" {
  name = "shortlink"
}


resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/shortlink-dev"
  retention_in_days = 14
}

#the role ECS itself borrows to start the task: pull the image, write logs
resource "aws_iam_role" "task_execution" {
  name = "shortlink-dev-task-execution"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}


resource "aws_iam_role_policy_attachment" "task_execution" {
  role       = aws_iam_role.task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_ecs_task_definition" "app" {
  family                   = "shortlink-dev"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.task_execution.arn

  container_definitions = jsonencode([{
    name         = "shortlink"
    image        = "${data.aws_ecr_repository.app.repository_url}:${var.image_tag}"
    essential    = true
    portMappings = [{ containerPort = 8080, protocol = "tcp" }]
    environment = [
      { name = "PORT", value = "8080" },
      { name = "APP_VERSION", value = var.image_tag },
      { name = "DATABASE_URL", value = "postgresql://shortlink:${module.database_vm.password}@${module.database_vm.private_ip}:5432/shortlink" },
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.app.name
        "awslogs-region"        = "ap-south-1"
        "awslogs-stream-prefix" = "ecs"
      }
    }
  }])

  lifecycle {
    ignore_changes = [container_definitions] # CI owns the image; OpenTofu only sets it at creation
  }
}

resource "aws_ecs_service" "app" {
  name            = "shortlink-dev"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = values(module.network.public_subnet_ids)
    security_groups  = [aws_security_group.tasks.id]
    assign_public_ip = true # no NAT gateway, so tasks need a public IP to reach ECR
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.tasks.arn
    container_name   = "shortlink"
    container_port   = 8080
  }

  depends_on = [aws_lb_listener.https] # the target group must be attached to a listener first

  lifecycle {
    ignore_changes = [task_definition] # OpenTofu creates the service; CI owns every deploy after that
  }
}