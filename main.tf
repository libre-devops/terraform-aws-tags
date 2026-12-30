###############################################################################
# Libre DevOps tagging module
#
# Produces one validated, merged tag map for AWS resources, plus each tag group on its own so
# callers can take just a subset (for example only the timestamp or the deployed-from tags). It
# creates no resources; it computes tags. Merge order (last wins): core (Environment, CostCentre,
# Owner), the LastUpdated plan timestamp, the deployed-from git context, then additional_tags.
# Each group has null/empty values trimmed, so any output is usable as-is.
###############################################################################
locals {
  # The characters AWS allows in a tag key or value in general: letters, digits, spaces and
  # _ . : / = + - @. Services vary, and some take more, so a map kept to these travels between them.
  tag_characters = "\\p{L}\\p{Z}\\p{N}_.:/=+\\-@"

  # Environment defaults to the Terraform workspace and is Title-cased for a consistent tag value.
  environment = title(coalesce(var.environment, terraform.workspace))

  core_tags = {
    Environment = local.environment
    CostCentre  = var.cost_centre
    Owner       = var.owner
  }

  # LastUpdated reflects the plan time. It changes on every run, so it shows a diff each plan;
  # set include_timestamp_tags = false if that noise is unwanted.
  timestamp_tags = var.include_timestamp_tags ? {
    LastUpdated = formatdate("YYYY-MM-DD'T'hh:mm:ssZ", plantimestamp())
  } : {}

  # Where the deployment came from. Trimmed so it is empty until deployed_branch / deployed_repo are
  # supplied (the terraform-aws action sets them in CI; see the variable descriptions). A branch name
  # may hold characters AWS refuses in a tag (# or ~, say), so those become hyphens and the value is
  # cut to the 256 character limit: a branch name should never be what fails a plan.
  deployed_tags = { for k, v in {
    DeployedBranch = var.deployed_branch
    DeployedRepo   = var.deployed_repo
  } : k => substr(replace(v, "/[^${local.tag_characters}]/", "-"), 0, 256) if v != null && v != "" }

  # Everything except the timestamp, for places where a tag change has a cost (a launch template
  # makes a new version, and an Auto Scaling group may then replace its instances).
  static_tags = { for k, v in merge(
    local.core_tags,
    local.deployed_tags,
    var.additional_tags,
  ) : k => v if v != null && v != "" }

  # The full set. additional_tags is merged last so it overrides any group; a final trim drops any
  # null/empty value an override might have introduced.
  tags = { for k, v in merge(
    local.core_tags,
    local.timestamp_tags,
    local.deployed_tags,
    var.additional_tags,
  ) : k => v if v != null && v != "" }

  # Found at plan instead of at apply. AWS keeps keys that begin with aws: for its own tags; the
  # module refuses that prefix in any case, to stay clear of it.
  invalid_tag_keys = [
    for k in keys(local.tags) : k
    if !can(regex("^[${local.tag_characters}]{1,128}$", k)) || startswith(lower(k), "aws:")
  ]
  invalid_tag_values = [
    for k, v in local.tags : k
    if !can(regex("^[${local.tag_characters}]{0,256}$", v))
  ]
}
