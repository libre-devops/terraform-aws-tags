locals {
  region = lookup(var.regions, var.loc, "eu-west-2")
}

# Complete call: every input exercised. environment is set explicitly to a valid stage code, the
# deployed-from context is forwarded from root variables (the terraform-aws action fills them in CI
# via TF_VAR_*), and extra tags are merged in.
module "tags" {
  source = "../../"

  environment = "prd"
  cost_centre = "1888/67"
  owner       = "platform@example.com"

  include_timestamp_tags = true

  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo

  additional_tags = {
    Application = "terraform-aws-tags"
    ManagedBy   = "Terraform"
  }
}

# The provider's default_tags (providers.tf) already carry static_tags, so this group sets only the
# timestamp itself. It lists everything in the region tagged with the same Application and Environment.
resource "aws_resourcegroups_group" "this" {
  name = "rg-${var.short}-${var.loc}-${terraform.workspace}-tags-001"
  tags = module.tags.timestamp_tags

  resource_query {
    query = jsonencode({
      ResourceTypeFilters = ["AWS::AllSupported"]
      TagFilters = [
        { Key = "Application", Values = [module.tags.additional_tags["Application"]] },
        { Key = "Environment", Values = [module.tags.environment] },
      ]
    })
  }
}
