# Once per AWS account, applied by the account owner from their machine, never by CI:
# the IAM OIDC identity provider that lets GitHub Actions jobs exchange their signed ID token for
# short-lived AWS credentials (sts:AssumeRoleWithWebIdentity). Every repository's CI roles
# (modules/github-oidc-roles) trust this one provider.
#
#   terraform -chdir=infra/aws-account init -backend-config="bucket=<state bucket>" -backend-config="region=<region>"
#   terraform -chdir=infra/aws-account apply
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
  # Partial configuration: bucket and region are given at init.
  backend "s3" {
    key          = "account/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

variable "region" {
  type    = string
  default = "us-east-2"
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { project = "ci-templates", managed-by = "terraform" }
  }
}

# No thumbprint: AWS verifies GitHub's OIDC endpoint against its own trusted certificate
# authorities, so a pinned thumbprint is no longer needed (and no longer breaks on rotation).
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

output "github_oidc_provider_arn" {
  value = aws_iam_openid_connect_provider.github.arn
}
