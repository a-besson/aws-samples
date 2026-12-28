locals {
  states = {
    vpc = data.terraform_remote_state.vpc.outputs
  }

  # aws-cli v2, pinned by tag and digest (public.ecr.aws/aws-cli/aws-cli), pulled through the ECR Public pull through cache
  # of the base stack: the first pull of an image must be done from your workstation, see the README of the base stack
  job_image = coalesce(
    var.job_image,
    "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${local.states.vpc.ecr_public_pull_through_prefix}/aws-cli/aws-cli:2.44.5@sha256:ac9e777bb646806860458cb4f10d89301e3208f3c0e8d44dc20fc47af12d0835",
  )
}

data "terraform_remote_state" "vpc" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "states/aws-lab/base"
    region = var.aws_region
  }
}

data "aws_caller_identity" "current" {}

# The job reaches S3 through the gateway endpoint of the base stack
data "aws_prefix_list" "s3" {
  name = "com.amazonaws.${var.aws_region}.s3"
}
