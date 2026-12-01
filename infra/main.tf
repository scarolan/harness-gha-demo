# The identity GitHub Actions uses to push images to Harness Artifact Registry: a
# project-scoped service account in scdemo (acme_corp/web_apps), so no personal PAT ever lands
# in GitHub. scripts/set-github-secrets.sh copies the token into the repo's Actions secrets.
#
#   export HARNESS_PLATFORM_API_KEY=<a scdemo PAT>   # the provider reads it from the environment
#   tofu -chdir=infra init && tofu -chdir=infra apply
#
# State is local (infra/terraform.tfstate, gitignored) and holds the token: keep it on the laptop.

terraform {
  required_providers {
    harness = {
      source  = "harness/harness"
      version = "~> 0.40"
    }
  }
}

variable "account_id" {
  type    = string
  default = "MmFlOTM0MmQtYTIxOC00Nz"
}

variable "org_id" {
  type    = string
  default = "acme_corp"
}

variable "project_id" {
  type    = string
  default = "web_apps"
}

# Only if the account requires authorization on custom webhook triggers: then the same token
# goes in the X-Api-Key header, and it needs to run pipelines too
variable "webhook_auth" {
  type    = bool
  default = false
}

provider "harness" {
  endpoint   = "https://scdemo.harness.io/gateway"
  account_id = var.account_id
}

resource "harness_platform_service_account" "github_actions" {
  identifier  = "github_actions"
  name        = "GitHub Actions"
  email       = "github_actions@service.harness.io"
  description = "scarolan/harness-gha-demo: pushes images to the gha-demo registry"
  account_id  = var.account_id
  org_id      = var.org_id
  project_id  = var.project_id
  tags        = ["ci:github-actions"]
}

resource "harness_platform_role_assignments" "har_push" {
  org_id                    = var.org_id
  project_id                = var.project_id
  resource_group_identifier = "_all_project_level_resources"
  role_identifier           = "_artifact_registry_contributor"
  principal {
    identifier = harness_platform_service_account.github_actions.identifier
    type       = "SERVICE_ACCOUNT"
  }
}

resource "harness_platform_role_assignments" "pipeline_executor" {
  count                     = var.webhook_auth ? 1 : 0
  org_id                    = var.org_id
  project_id                = var.project_id
  resource_group_identifier = "_all_project_level_resources"
  role_identifier           = "_pipeline_executor"
  principal {
    identifier = harness_platform_service_account.github_actions.identifier
    type       = "SERVICE_ACCOUNT"
  }
}

resource "harness_platform_apikey" "github_actions" {
  identifier  = "github_actions_key"
  name        = "GitHub Actions key"
  parent_id   = harness_platform_service_account.github_actions.identifier
  apikey_type = "SERVICE_ACCOUNT"
  account_id  = var.account_id
  org_id      = var.org_id
  project_id  = var.project_id
}

resource "harness_platform_token" "github_actions" {
  identifier  = "github_actions_token"
  name        = "GitHub Actions token"
  parent_id   = harness_platform_service_account.github_actions.identifier
  apikey_id   = harness_platform_apikey.github_actions.identifier
  apikey_type = "SERVICE_ACCOUNT"
  account_id  = var.account_id
  org_id      = var.org_id
  project_id  = var.project_id

  depends_on = [harness_platform_role_assignments.har_push]
}

output "har_token" {
  value     = harness_platform_token.github_actions.value
  sensitive = true
}
