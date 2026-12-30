output "resource_group_arn" {
  description = "ARN of the tagged resource group."
  value       = aws_resourcegroups_group.this.arn
}

output "tags" {
  description = "The tag map produced by the module."
  value       = module.tags.tags
}
