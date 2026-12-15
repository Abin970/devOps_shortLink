data "aws_caller_identity" "current" {}   # asks AWS "which account am I in?"

locals {
    account_id          = data.aws_caller_identity.current.account_id
    deploy_policy_arn   = "arn:aws:iam::${local.account_id}:policy/shortlink-ci-ecs-deploy"
}

# --- the five existing objects, by their real IDs ---
#import {
#    to = aws_iam_openid_connect_provider.github
#    id = "arn:aws:iam::${local.account_id}:oidc-provider/token.actions.githubusercontent.com"
#}
#
#import {
#    to = aws_iam_role.ci
#    id = "shortlink-ci"
#}
#
#import {
#  to = aws_iam_role_policy.ecr_push
#  id = "shortlink-ci:shortlink-ecr-push"        # role:policy name
#}
#
#import {
#  to = aws_iam_policy.ecs_deploy
#  id = local.deploy_policy_arn
#}
#
#import {
#  to = aws_iam_role_policy_attachment.ecs_deploy
#  id = "shortlink-ci/${local.deploy_policy_arn}"  # role/policy ARN
#}

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
}

resource "aws_iam_role" "ci" {
  name = "shortlink-ci"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "GitHubMasterOnly"
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:sub" = "repo:Abin970@71126147/devOps_shortLink@1454037247:ref:refs/heads/master"
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "ecr_push" {
  name = "shortlink-ecr-push"
  role = aws_iam_role.ci.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrLogin"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Sid    = "EcrPushShortlinkOnly"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
        ]
        Resource = aws_ecr_repository.app.arn   # a reference, no account number typed
      },
    ]
  })
}


resource "aws_iam_policy" "ecs_deploy" {
  name        = "shortlink-ci-ecs-deploy"
  description = " ReadAndRegisterTaskDefinitions,UpdateShortlinkService, WaitForRollout,PassExecutionRoleToEcs"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadAndRegisterTaskDefinitions"
        Effect   = "Allow"
        Action   = ["ecs:DescribeTaskDefinition", "ecs:RegisterTaskDefinition"]
        Resource = "*"
      },
      {
        Sid      = "UpdateShortlinkService"
        Effect   = "Allow"
        Action   = ["ecs:DescribeServices", "ecs:UpdateService"]
        Resource = "arn:aws:ecs:ap-south-1:${local.account_id}:service/shorlink-e6uc8u/shortlink-def-234ck0-service-f9jp7s83"
      },
      {
        Sid      = "WaitForRollout"
        Effect   = "Allow"
        Action   = ["ecs:DescribeTasks", "ecs:ListTasks"]
        Resource = "*"
      },
      {
        Sid      = "PassExecutionRoleToEcs"
        Effect   = "Allow"
        Action   = "iam:PassRole"
        Resource = "arn:aws:iam::${local.account_id}:role/shortlink-task-execution"
        Condition = {
          StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" }
        }
      },
    ]
  })
}


resource "aws_iam_role_policy_attachment" "ecs_deploy" {
  role       = aws_iam_role.ci.name
  policy_arn = aws_iam_policy.ecs_deploy.arn
}


#├─────┼───────────────────────┼─────────────────┼────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤
#│ 1   │ Merge: job 2 logs in  │ GitHub Actions  │ shortlink-ci               │ The OIDC provider vouches for GitHub's token, and the role's trust      │
#│     │                       │                 │                            │ policy lets only this repo's master borrow it                           │
#├─────┼───────────────────────┼─────────────────┼────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤
#│ 2   │ Job 2 pushes the      │ GitHub Actions  │ shortlink-ci               │ Inline policy shortlink-ecr-push: get a login token, and upload to the  │
#│     │ image                 │                 │                            │ shortlink repository only                                               │
#├─────┼───────────────────────┼─────────────────┼────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤
#│ 3   │ Job 3 deploys         │ GitHub Actions  │ shortlink-ci again         │ Managed policy shortlink-ci-ecs-deploy: read and register task          │
#│     │                       │                 │                            │ definitions, update the service, watch the tasks                        │
#├─────┼───────────────────────┼─────────────────┼────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤
#│ 4   │ Job 3 hands ECS the   │ Still the CI    │ shortlink-ci               │ iam:PassRole, only for shortlink-task-execution, and only to ECS. CI    │
#│     │ new definition        │ role            │                            │ can name that role but can't use it                                     │
#├─────┼───────────────────────┼─────────────────┼────────────────────────────┼─────────────────────────────────────────────────────────────────────────┤