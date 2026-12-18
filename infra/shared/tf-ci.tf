locals {
  github_repo = "repo:Abin970@71126147/devOps_shortLink@1454037247"
}

# ---------- plan: read-only, pull requests and any branch ----------

resource "aws_iam_role" "tf_plan" {
  name = "shortlink-tf-plan"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = { "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com" }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = [
            "${local.github_repo}:pull_request",
            "${local.github_repo}:ref:refs/heads/*",
          ]
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "tf_plan_read" {
  role       = aws_iam_role.tf_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ---------- apply: can change things, master only ----------
resource "aws_iam_role" "tf_apply" {
  name = "shortlink-tf-apply"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "${local.github_repo}:ref:refs/heads/master"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "tf_apply_power" {
  role       = aws_iam_role.tf_apply.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

resource "aws_iam_role_policy" "tf_apply_iam" {
  name = "scopped-iam"
  role = aws_iam_role.tf_apply.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageOnlyProjectRolesAndProfiles"
        Effect = "Allow"
        Action = [
          "iam:CreateRole", "iam:DeleteRole", "iam:GetRole", "iam:UpdateAssumeRolePolicy",
          "iam:TagRole", "iam:UntagRole", "iam:ListRoleTags",
          "iam:PutRolePolicy", "iam:DeleteRolePolicy", "iam:GetRolePolicy", "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole",
          "iam:CreateInstanceProfile", "iam:DeleteInstanceProfile", "iam:GetInstanceProfile",
          "iam:AddRoleToInstanceProfile", "iam:RemoveRoleFromInstanceProfile",
          "iam:TagInstanceProfile", "iam:UntagInstanceProfile", "iam:PassRole",
        ]
        Resource = [
          "arn:aws:iam::${local.account_id}:role/shortlink-dev-*",
          "arn:aws:iam::${local.account_id}:role/shortlink-prod-*",
          "arn:aws:iam::${local.account_id}:instance-profile/shortlink-dev-*",
          "arn:aws:iam::${local.account_id}:instance-profile/shortlink-prod-*",
        ]
      },
      {
        Sid    = "AttachOnlyTheTwoPoliciesWeUse"
        Effect = "Allow"
        Action = ["iam:AttachRolePolicy", "iam:DetachRolePolicy"]
        Resource = [
          "arn:aws:iam::${local.account_id}:role/shortlink-dev-*",
          "arn:aws:iam::${local.account_id}:role/shortlink-prod-*",
        ]
        Condition = {
          ArnEquals = {
            "iam:PolicyARN" = [
              "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
              "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy",
            ]
          }
        }
      },
    ]
  })
}

output "tf_plan_role_arn" {
  value = aws_iam_role.tf_plan.arn
}

output "tf_apply_role_arn" {
  value = aws_iam_role.tf_apply.arn
}