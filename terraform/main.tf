# Optional stretch: manage the permission sets and assignments as code.
# Run after Part 3, once Okta has pushed the AWS-S3-Analysts group.
# Auth: a profile in the account that runs Identity Center (the delegated admin account).

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Identity Center lives in its primary Region, not where workloads run.
provider "aws" {
  region = "us-east-1"
}

variable "target_account_id" {
  description = "Member account that gets the S3-Analyst assignment (Jason-labs)"
  type        = string
}

data "aws_ssoadmin_instances" "this" {}

locals {
  instance_arn      = tolist(data.aws_ssoadmin_instances.this.arns)[0]
  identity_store_id = tolist(data.aws_ssoadmin_instances.this.identity_store_ids)[0]
}

# Groups come from Okta through SCIM, so Terraform only looks them up.
data "aws_identitystore_group" "s3_analysts" {
  identity_store_id = local.identity_store_id
  alternate_identifier {
    unique_attribute {
      attribute_path  = "DisplayName"
      attribute_value = "AWS-S3-Analysts"
    }
  }
}

resource "aws_ssoadmin_permission_set" "s3_analyst" {
  name             = "S3-Analyst"
  instance_arn     = local.instance_arn
  session_duration = "PT1H"
}

resource "aws_ssoadmin_permission_set_inline_policy" "s3_analyst" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.s3_analyst.arn
  inline_policy      = file("${path.module}/../docs/s3-analyst-policy.json")
}

resource "aws_ssoadmin_account_assignment" "s3_analyst" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.s3_analyst.arn
  principal_type     = "GROUP"
  principal_id       = data.aws_identitystore_group.s3_analysts.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = var.target_account_id
}
