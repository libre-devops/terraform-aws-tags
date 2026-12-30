locals {
  region = lookup(var.regions, var.loc, "eu-west-2")
}

# Minimal call: the two required inputs (cost_centre, owner). Environment defaults to the Terraform
# workspace. deployed_branch / deployed_repo are forwarded from root variables that the action fills
# in CI (TF_VAR_*), the standard pattern for the DeployedBranch / DeployedRepo tags.
module "tags" {
  source = "../../"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}

# The tag map on a resource: a resource group, which costs nothing. In AWS a group is a saved tag
# query, so this one lists everything in the region that carries the same CostCentre and Environment.
resource "aws_resourcegroups_group" "this" {
  name = "rg-${var.short}-${var.loc}-${terraform.workspace}-tags"
  tags = module.tags.tags

  resource_query {
    query = jsonencode({
      ResourceTypeFilters = ["AWS::AllSupported"]
      TagFilters = [
        { Key = "CostCentre", Values = [module.tags.core_tags["CostCentre"]] },
        { Key = "Environment", Values = [module.tags.environment] },
      ]
    })
  }
}
