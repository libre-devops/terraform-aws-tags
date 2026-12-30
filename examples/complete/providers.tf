# default_tags puts the map on every taggable resource this provider creates, so no resource has to
# repeat it. static_tags is used rather than tags: a LastUpdated here would change every resource on
# every run.
provider "aws" {
  region = local.region

  default_tags {
    tags = module.tags.static_tags
  }
}
