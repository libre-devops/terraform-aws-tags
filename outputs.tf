output "additional_tags" {
  description = "The additional_tags input, echoed back for convenience."
  value       = var.additional_tags
}

output "core_tags" {
  description = "Just the core tags: Environment, CostCentre, Owner."
  value       = local.core_tags
}

output "deployed_tags" {
  description = "Just the deployed-from tags (DeployedBranch, DeployedRepo). Empty until those inputs are set."
  value       = local.deployed_tags
}

output "environment" {
  description = "The resolved (Title-cased) Environment tag value."
  value       = local.environment
}

output "static_tags" {
  description = "The full merged tag map without LastUpdated, for places where a tag change has a cost (for example a launch template, which makes a new version on every change)."
  value       = local.static_tags
}

# The limits are checked here, on the assembled map, so that a plan fails rather than an apply.
output "tags" {
  description = "The full merged tag map to apply to resources (tags = module.tags.tags)."
  value       = local.tags

  precondition {
    condition     = length(local.tags) <= 50
    error_message = "The merged map has ${length(local.tags)} tags, and AWS allows 50 on a resource."
  }

  precondition {
    condition     = length(local.invalid_tag_keys) == 0
    error_message = "These tag keys are outside what AWS allows across services: ${join(", ", local.invalid_tag_keys)}. A key is 1 to 128 letters, digits, spaces and _ . : / = + - @, and does not start with aws:, which AWS keeps for its own tags."
  }

  precondition {
    condition     = length(local.invalid_tag_values) == 0
    error_message = "The values of these tags are outside what AWS allows across services: ${join(", ", local.invalid_tag_values)}. A value is up to 256 letters, digits, spaces and _ . : / = + - @."
  }
}

output "timestamp_tags" {
  description = "Just the timestamp tags (LastUpdated). Empty when include_timestamp_tags is false."
  value       = local.timestamp_tags
}
