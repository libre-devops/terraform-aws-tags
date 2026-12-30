terraform {
  required_version = ">= 1.17.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }

  # The bucket, region and key come from init (-backend-config). The lock is a file beside the state.
  backend "s3" {
    use_lockfile = true
  }
}
