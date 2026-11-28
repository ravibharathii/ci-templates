# The trust policies and the guard, checked on a plan with a mocked AWS provider (no AWS calls).
mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
}

variables {
  name_prefix        = "sample"
  github_repository  = "octo/sample"
  oidc_provider_arn  = "arn:aws:iam::111111111111:oidc-provider/token.actions.githubusercontent.com"
  deploy_environment = "dev"
  plan_policy_json   = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
  deploy_policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
}

run "trust_is_exact" {
  command = plan

  assert {
    condition = jsondecode(aws_iam_role.ci["plan"].assume_role_policy).Statement[0].Condition.StringEquals == {
      "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
      "token.actions.githubusercontent.com:sub" = ["repo:octo/sample:pull_request", "repo:octo/sample:ref:refs/heads/main"]
    }
    error_message = "The plan role must trust only this repository's pull requests and main, for STS."
  }

  assert {
    condition = jsondecode(aws_iam_role.ci["deploy"].assume_role_policy).Statement[0].Condition.StringEquals == {
      "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
      "token.actions.githubusercontent.com:sub" = ["repo:octo/sample:environment:dev"]
    }
    error_message = "The deploy role must trust only the one environment, for STS."
  }

  assert {
    condition = alltrue([
      for role in aws_iam_role.ci : jsondecode(role.assume_role_policy).Statement[0].Principal.Federated == var.oidc_provider_arn
    ])
    error_message = "Only the GitHub OIDC provider is trusted."
  }

  assert {
    condition     = !strcontains(aws_iam_role.ci["plan"].assume_role_policy, "*") && !strcontains(aws_iam_role.ci["deploy"].assume_role_policy, "*")
    error_message = "No wildcard anywhere in a trust policy."
  }
}

run "both_roles_get_the_guard" {
  command = plan

  assert {
    condition     = toset(keys(aws_iam_role_policy.guard)) == toset(["plan", "deploy"])
    error_message = "Every CI role must carry the guard policy."
  }

  assert {
    condition = jsondecode(aws_iam_role_policy.guard["deploy"].policy).Statement[0].Resource == [
      "arn:aws:iam::111111111111:role/sample-ci-plan",
      "arn:aws:iam::111111111111:role/sample-ci-deploy",
    ]
    error_message = "The guard denies changes to both CI roles."
  }

  assert {
    condition     = contains(jsondecode(aws_iam_role_policy.guard["deploy"].policy).Statement[1].Action, "iam:CreateAccessKey")
    error_message = "The guard denies long-lived keys."
  }
}

run "a_wildcard_repository_is_rejected" {
  command = plan

  variables {
    github_repository = "octo/*"
  }

  expect_failures = [var.github_repository]
}

# A repository with immutable subjects (owner and repository IDs in `sub`) passes its prefix,
# as `gh api repos/<owner>/<repo>/actions/oidc/customization/sub` prints it.
run "immutable_subject_prefix" {
  command = plan

  variables {
    subject_prefix = "repo:octo@1/sample@2"
  }

  assert {
    condition     = jsondecode(aws_iam_role.ci["plan"].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == ["repo:octo@1/sample@2:pull_request", "repo:octo@1/sample@2:ref:refs/heads/main"]
    error_message = "The plan role must trust the immutable subjects."
  }

  assert {
    condition     = jsondecode(aws_iam_role.ci["deploy"].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == ["repo:octo@1/sample@2:environment:dev"]
    error_message = "The deploy role must trust the immutable environment subject."
  }
}

run "the_prefix_must_be_this_repository" {
  command = plan

  variables {
    subject_prefix = "repo:someone@9/other@8"
  }

  expect_failures = [var.subject_prefix]
}
