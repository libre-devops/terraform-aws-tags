<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform AWS Tags

A small module that produces one validated, merged tag map for AWS resources.

[![CI](https://github.com/libre-devops/terraform-aws-tags/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-aws-tags/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-aws-tags?sort=semver&label=release)](https://github.com/libre-devops/terraform-aws-tags/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-aws-tags)](./LICENSE)

---

## Overview

This module computes a consistent tag map and creates no resources, so it requires no provider.
Call it once and apply its output to your resources (`tags = module.tags.tags`). It needs two
inputs (`cost_centre` and `owner`), takes an optional `environment` that defaults to the workspace,
and assembles the rest:

| Tag | Source |
|-----|--------|
| `Environment` | `environment` (Title-cased), defaults to the Terraform workspace |
| `CostCentre` | `cost_centre` (for example `1888/67`) |
| `Owner` | `owner` |
| `LastUpdated` | the plan timestamp, when `include_timestamp_tags` is true (default) |
| `DeployedBranch`, `DeployedRepo` | the `deployed_branch` / `deployed_repo` inputs (see "CI-derived tags" below); omitted when empty |
| anything in `additional_tags` | merged last, so it overrides any of the above |

Empty or null values are trimmed, so a tag is never emitted blank.

As well as the full `tags` output, each group is exposed on its own so you can apply just a subset:
`core_tags`, `timestamp_tags`, `deployed_tags` and `additional_tags` (plus `environment`), each
trimmed the same way. `static_tags` is the full map without `LastUpdated`.

### AWS tag limits

A tag that AWS refuses fails the apply, part of the way through. The module fails the plan instead:

| Limit | Rule |
|-------|------|
| Tags on a resource | 50 at most |
| Key | 1 to 128 characters |
| Value | up to 256 characters |
| Characters | letters, digits, spaces and `_ . : / = + - @` |
| Reserved | a key does not start with `aws:` |

The character set is the one AWS allows in general. Some services accept more, and a map kept to
this set works on all of them. `deployed_branch` and `deployed_repo` are not refused: characters
outside the set become hyphens and the value is cut to 256 characters, so a branch name never
fails a plan.

### CI-derived tags

The module cannot read git itself (it is pure HCL and pulls in no providers), so `deployed_branch`
and `deployed_repo` are plain inputs. Terraform's `TF_VAR_*` only populates *root* variables, not a
child module's inputs, so the chain is: the `terraform-aws` action exports `TF_VAR_deployed_branch`
and `TF_VAR_deployed_repo` in CI, your stack declares matching root variables (auto-filled from those),
and forwards them to this module. They are empty (and omitted from the tags) when run locally.

```hcl
variable "deployed_branch" { type = string, default = "" } # auto-filled by TF_VAR_deployed_branch in CI
variable "deployed_repo"   { type = string, default = "" } # auto-filled by TF_VAR_deployed_repo in CI

module "tags" {
  source = "libre-devops/tags/aws"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}
```

## Azure equivalent

| Azure | AWS | Notes |
|-------|-----|-------|
| Azure Resource Manager tags | AWS tags (AWS Resource Groups Tagging API) | Both allow 50 tags on a resource and values of up to 256 characters. An AWS key is at most 128 characters and is case sensitive; an Azure tag name is at most 512 and is not. |
| Microsoft Cost Management | AWS Billing and Cost Management (cost allocation tags) | Azure groups costs by any tag. AWS does so only for a tag that is activated as a cost allocation tag, which this module does not do. |

Libre DevOps Azure module: [terraform-azurerm-tags](https://github.com/libre-devops/terraform-azurerm-tags).

## Usage

Pass the map to each module or resource by reference:

```hcl
module "tags" {
  source  = "libre-devops/tags/aws"
  version = "~> 6.0"

  cost_centre = var.cost_centre
  owner       = var.owner
  # environment defaults to the Terraform workspace
}

resource "aws_resourcegroups_group" "this" {
  name = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  tags = module.tags.tags

  resource_query {
    query = jsonencode({
      ResourceTypeFilters = ["AWS::AllSupported"]
      TagFilters          = [{ Key = "CostCentre", Values = [module.tags.core_tags["CostCentre"]] }]
    })
  }
}
```

Or set it once on the provider, and every taggable resource that provider creates carries it:

```hcl
provider "aws" {
  region = local.region

  default_tags {
    tags = module.tags.static_tags
  }
}
```

The `LastUpdated` tag changes on every run, so it shows a diff each plan; set
`include_timestamp_tags = false` to omit it. In `default_tags` it would change every resource on
every run, and on a launch template it makes a new version each time, so use `static_tags` in both
places.

`CostCentre` and `Owner` split the bill in Cost Explorer once they are activated as cost allocation
tags in Billing. A key shows there up to 24 hours after it is first set on a resource.

## Examples

- [`examples/minimal`](./examples/minimal) - the two required inputs only, with the map set on a
  resource.
- [`examples/complete`](./examples/complete) - every input, with the map set on the provider's
  `default_tags`.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**; the recipes wrap
the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers) module (the
same engine the `libre-devops/terraform-aws` action runs). Install just with `brew install just`,
or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just validate`, `just scan`, `just pwsh-analyze`, `just test`,
`just plan`/`just apply`/`just destroy`/`just e2e` (mirror the action), and `just docs`. Release with
`just increment-release [patch|minor|major]`; the Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) and are
mirrored in the table below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.
