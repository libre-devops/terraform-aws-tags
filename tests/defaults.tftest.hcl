# Plan-time tests for the tagging module. It creates no resources and needs no provider:
#   terraform init -backend=false && terraform test

variables {
  cost_centre = "1888/67"
  owner       = "platform@example.com"
  environment = "dev"
}

run "produces_core_tags" {
  command = plan

  assert {
    condition     = output.tags["Environment"] == "Dev"
    error_message = "Environment should be Title-cased."
  }
  assert {
    condition     = output.tags["CostCentre"] == "1888/67"
    error_message = "CostCentre should pass through unchanged."
  }
  assert {
    condition     = output.tags["Owner"] == "platform@example.com"
    error_message = "Owner should pass through unchanged."
  }
}

run "trims_empty_deployed_tags" {
  command = plan

  assert {
    condition     = !contains(keys(output.tags), "DeployedBranch") && !contains(keys(output.tags), "DeployedRepo")
    error_message = "Empty deployed tags should be trimmed from the output."
  }
}

run "exposes_tag_groups_separately" {
  command = plan

  assert {
    condition     = output.core_tags["CostCentre"] == "1888/67" && length(output.core_tags) == 3
    error_message = "core_tags should expose only the three core tags."
  }
  assert {
    condition     = contains(keys(output.timestamp_tags), "LastUpdated")
    error_message = "timestamp_tags should expose the LastUpdated tag."
  }
  assert {
    condition     = length(output.deployed_tags) == 0
    error_message = "deployed_tags should be empty when no deployed_* inputs are set."
  }
}

run "sets_deployed_tags_when_supplied" {
  command = plan

  variables {
    deployed_branch = "main"
    deployed_repo   = "https://github.com/libre-devops/terraform-aws-tags"
  }

  assert {
    condition     = output.tags["DeployedBranch"] == "main"
    error_message = "DeployedBranch should be set from the variable."
  }
  assert {
    condition     = output.tags["DeployedRepo"] == "https://github.com/libre-devops/terraform-aws-tags"
    error_message = "DeployedRepo should be set from the variable, with the URL left as it is."
  }
  assert {
    condition     = output.deployed_tags["DeployedBranch"] == "main" && length(output.deployed_tags) == 2
    error_message = "deployed_tags should expose just the deployed-from tags when supplied."
  }
}

# A branch name is not something a caller chooses for AWS, so it is made safe rather than refused.
run "makes_a_branch_name_safe" {
  command = plan

  variables {
    deployed_branch = "fix/#123~tidy (retry)"
  }

  assert {
    condition     = output.tags["DeployedBranch"] == "fix/-123-tidy -retry-"
    error_message = "Characters AWS refuses in a tag should become hyphens."
  }
}

run "cuts_a_long_branch_name" {
  command = plan

  variables {
    deployed_branch = join("", [for i in range(30) : "0123456789"])
  }

  assert {
    condition     = length(output.tags["DeployedBranch"]) == 256
    error_message = "A deployed tag should be cut to the 256 characters AWS allows."
  }
}

run "additional_tags_win" {
  command = plan

  variables {
    additional_tags = { Owner = "override@example.com", Application = "demo" }
  }

  assert {
    condition     = output.tags["Owner"] == "override@example.com"
    error_message = "additional_tags should override core tags (merged last)."
  }
  assert {
    condition     = output.tags["Application"] == "demo"
    error_message = "additional_tags should be merged into the output."
  }
}

run "timestamp_can_be_disabled" {
  command = plan

  variables {
    include_timestamp_tags = false
  }

  assert {
    condition     = !contains(keys(output.tags), "LastUpdated")
    error_message = "LastUpdated should be omitted when include_timestamp_tags is false."
  }
}

run "static_tags_leave_out_the_timestamp" {
  command = plan

  variables {
    additional_tags = { Application = "demo" }
  }

  assert {
    condition     = !contains(keys(output.static_tags), "LastUpdated")
    error_message = "static_tags should never carry LastUpdated."
  }
  assert {
    condition     = length(output.static_tags) == length(output.tags) - 1
    error_message = "static_tags should be the full map less the timestamp."
  }
}

run "takes_every_character_aws_allows" {
  command = plan

  variables {
    additional_tags = { "Team:Name_1.a/b=c+d-e@f" = "Plätform Téam 1 _.:/=+-@" }
  }

  assert {
    condition     = output.tags["Team:Name_1.a/b=c+d-e@f"] == "Plätform Téam 1 _.:/=+-@"
    error_message = "Letters of any language, digits, spaces and _ . : / = + - @ should all pass."
  }
}

run "takes_fifty_tags" {
  command = plan

  variables {
    include_timestamp_tags = false
    additional_tags        = { for i in range(47) : "Extra${i}" => "value" }
  }

  assert {
    condition     = length(output.tags) == 50
    error_message = "Fifty tags is the AWS limit and should pass."
  }
}

run "refuses_more_than_fifty_tags" {
  command = plan

  variables {
    include_timestamp_tags = false
    additional_tags        = { for i in range(48) : "Extra${i}" => "value" }
  }

  expect_failures = [output.tags]
}

run "refuses_the_reserved_prefix_in_a_key" {
  command = plan

  variables {
    additional_tags = { "AWS:CreatedBy" = "me" }
  }

  expect_failures = [output.tags]
}

# AWS reserves the prefix for keys; a value may hold it.
run "takes_the_prefix_in_a_value" {
  command = plan

  variables {
    additional_tags = { Source = "aws:cloudformation" }
  }

  assert {
    condition     = output.tags["Source"] == "aws:cloudformation"
    error_message = "A value that begins with aws: should pass."
  }
}

run "refuses_a_character_aws_does_not_take" {
  command = plan

  variables {
    owner = "Research & Development"
  }

  expect_failures = [output.tags]
}

run "refuses_a_key_that_is_too_long" {
  command = plan

  variables {
    additional_tags = { (join("", [for i in range(129) : "k"])) = "value" }
  }

  expect_failures = [output.tags]
}

run "refuses_a_value_that_is_too_long" {
  command = plan

  variables {
    additional_tags = { Notes = join("", [for i in range(257) : "v"]) }
  }

  expect_failures = [output.tags]
}
