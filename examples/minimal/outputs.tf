output "resource_group_arn" {
  description = "ARN of the tagged resource group."
  value       = module.rg.arns[local.rg_name]
}

output "tags" {
  description = "The tag map produced by the module."
  value       = module.tags.tags
}
