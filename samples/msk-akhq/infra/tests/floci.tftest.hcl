# Applies this stack on the Floci emulator with fake credentials (never on a real account).
# Run with `task msk-akhq:test`; CI runs it in the `terraform` job of _build-sample.yml.
# It checks the wiring of the resources, not the IAM policies nor the containers.

variables {
  floci_endpoint = "http://localhost:4566"
  state_bucket   = "floci-state"
}

# Overrides the provider of main.tf: every call goes to the emulator.
provider "aws" {
  region                      = "eu-west-3"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    acm            = var.floci_endpoint
    appautoscaling = var.floci_endpoint
    cloudwatchlogs = var.floci_endpoint
    ec2            = var.floci_endpoint
    ecs            = var.floci_endpoint
    elbv2          = var.floci_endpoint
    iam            = var.floci_endpoint
    kafka          = var.floci_endpoint
    sts            = var.floci_endpoint
  }
}

# The base stack lives in the real S3 backend: its outputs are replaced by the default network of Floci.
# Floci >= 2.6 derives the ids of the default VPC and subnets from the region: the same ones in every container.
override_data {
  target = data.terraform_remote_state.vpc
  values = {
    outputs = {
      vpc_id               = "vpc-10dff3c350ce3f40b"
      kms_key_arn          = "arn:aws:kms:eu-west-3:000000000000:key/00000000-0000-0000-0000-000000000000"
      subnets_private_ids  = ["subnet-8f909821921c3ffca", "subnet-7c33e29c9b4c3e78b", "subnet-7decef17a02f35f39"]
      subnets_private_cidr = ["172.31.0.0/20", "172.31.16.0/20", "172.31.32.0/20"]
      subnets_public_ids   = ["subnet-8f909821921c3ffca", "subnet-7c33e29c9b4c3e78b", "subnet-7decef17a02f35f39"]
    }
  }
}

# Floci starts a real container for every ECS service task and then cannot delete the cluster: the service is
# replaced by a mock, the cluster, task definition, load balancer, MSK cluster and IAM roles are still applied.
override_resource {
  target = aws_ecs_service.ecs_service
}

# Floci >= 2.3 rejects a listener certificate the account does not have: import a throwaway one first.
run "certificate" {
  command = apply

  module {
    source = "./tests/fixtures/acm"
  }
}

run "apply_on_floci" {
  command = apply

  variables {
    acm_certificate_arn = run.certificate.certificate_arn
  }

  assert {
    condition     = module.msk_cluster[0].arn != ""
    error_message = "The MSK cluster was not created"
  }

  assert {
    condition     = aws_ecs_task_definition.ecs_task_app.family == "lab-msk-akhq-container"
    error_message = "The AKHQ task definition was not registered"
  }
}
