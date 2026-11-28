# Two roles for one repository's pipeline, trusted only through the account's GitHub OIDC
# provider (infra/aws-account):
#   <prefix>-ci-plan    for the repository's pull requests and its main branch (read-only work);
#   <prefix>-ci-deploy  for jobs that run in one GitHub environment (after its approval).
# Both get a guard policy the caller cannot leave out: no change to these roles or to OIDC
# providers, and no IAM users or access keys. The caller supplies what each role may do.
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
}

variable "name_prefix" {
  description = "Role names are <prefix>-ci-plan and <prefix>-ci-deploy."
  type        = string
}

variable "github_repository" {
  description = "owner/name of the only repository whose jobs may assume these roles."
  type        = string
  validation {
    condition     = can(regex("^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$", var.github_repository))
    error_message = "Use owner/name, without wildcards."
  }
}

variable "subject_prefix" {
  description = <<-EOT
    The start of the token's sub claim. Null: repo:<owner>/<name>. A repository with immutable
    subjects puts the owner and repository IDs in it; pass the sub_claim_prefix that
    `gh api repos/<owner>/<name>/actions/oidc/customization/sub` prints.
  EOT
  type        = string
  default     = null
  validation {
    condition = var.subject_prefix == null || can(regex(
      "^repo:${replace(split("/", var.github_repository)[0], ".", "\\.")}(@[0-9]+)?/${replace(split("/", var.github_repository)[1], ".", "\\.")}(@[0-9]+)?$",
      var.subject_prefix
    ))
    error_message = "The prefix must name github_repository, optionally with its owner and repository IDs."
  }
}

variable "oidc_provider_arn" {
  type = string
}

variable "plan_refs" {
  description = "Besides pull requests, the branches whose jobs may plan."
  type        = list(string)
  default     = ["refs/heads/main"]
}

variable "deploy_environment" {
  description = "The GitHub environment whose jobs may deploy, for example dev."
  type        = string
}

variable "plan_policy_json" {
  description = "What the plan role may do (read-only)."
  type        = string
}

variable "deploy_policy_json" {
  description = "What the deploy role may do."
  type        = string
}

variable "max_session_duration" {
  type    = number
  default = 3600
}

locals {
  issuer  = "token.actions.githubusercontent.com"
  subject = coalesce(var.subject_prefix, "repo:${var.github_repository}")
  plan_subjects = concat(
    ["${local.subject}:pull_request"],
    [for ref in var.plan_refs : "${local.subject}:ref:${ref}"],
  )
  deploy_subjects = ["${local.subject}:environment:${var.deploy_environment}"]
  plan_name       = "${var.name_prefix}-ci-plan"
  deploy_name     = "${var.name_prefix}-ci-deploy"
}

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id

  # Exact subjects, never a wildcard: a fork, another repository, branch or environment cannot
  # assume the role.
  trust_policies = {
    for key, subjects in { plan = local.plan_subjects, deploy = local.deploy_subjects } : key => {
      Version                   = "2012-10-17"
      Statement = [{
        Effect    = "Allow"
        Action    = "sts:AssumeRoleWithWebIdentity"
        Principal = { Federated = var.oidc_provider_arn }
        Condition = {
          StringEquals = {
            "${local.issuer}:aud" = "sts.amazonaws.com"
            "${local.issuer}:sub" = subjects
          }
        }
      }]
    }
  }

  guard_policy = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "NoChangesToThePipelinesOwnRoles"
        Effect = "Deny"
        NotAction = [
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
        ]
        Resource = [
          "arn:aws:iam::${local.account_id}:role/${local.plan_name}",
          "arn:aws:iam::${local.account_id}:role/${local.deploy_name}",
        ]
      },
      {
        Sid    = "NoNewTrustOrLongLivedKeys"
        Effect = "Deny"
        Action = [
          "iam:CreateOpenIDConnectProvider",
          "iam:DeleteOpenIDConnectProvider",
          "iam:UpdateOpenIDConnectProviderThumbprint",
          "iam:AddClientIDToOpenIDConnectProvider",
          "iam:RemoveClientIDFromOpenIDConnectProvider",
          "iam:TagOpenIDConnectProvider",
          "iam:CreateSAMLProvider",
          "iam:CreateUser",
          "iam:CreateAccessKey",
          "iam:CreateLoginProfile",
        ]
        Resource = "*"
      },
    ]
  }
}

resource "aws_iam_role" "ci" {
  for_each = { plan = local.plan_name, deploy = local.deploy_name }

  name                 = each.value
  assume_role_policy   = jsonencode(local.trust_policies[each.key])
  max_session_duration = var.max_session_duration
}

resource "aws_iam_role_policy" "permissions" {
  for_each = { plan = var.plan_policy_json, deploy = var.deploy_policy_json }

  name   = "permissions"
  role   = aws_iam_role.ci[each.key].id
  policy = each.value
}

resource "aws_iam_role_policy" "guard" {
  for_each = aws_iam_role.ci

  name   = "guard"
  role   = each.value.id
  policy = jsonencode(local.guard_policy)
}

output "plan_role_arn" {
  value = aws_iam_role.ci["plan"].arn
}

output "deploy_role_arn" {
  value = aws_iam_role.ci["deploy"].arn
}
