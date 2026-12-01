#!/usr/bin/env bash
# Set the GitHub Actions secrets that let ci.yml push to HAR and hand off to Harness.
#
#   ./scripts/set-github-secrets.sh <webhook-url> [--api-key]
#
# <webhook-url>  trigger github_actions's URL: in the Harness UI, pipeline gha_demo, Triggers,
#                the trigger's "Copy as cURL" (the URL part, ending in triggerIdentifier=github_actions)
# --api-key      also set HARNESS_API_KEY to the service account token, for accounts that
#                require authorization on custom webhooks (apply infra/ with -var webhook_auth=true)
#
# Reads the token from infra/'s OpenTofu state and pipes it straight into `gh secret set`, so it
# never prints or lands in a file. Needs: gh (logged in as the repo owner), tofu, infra/ applied.
set -euo pipefail

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }
[ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ] && usage
[ $# -ge 1 ] || usage 1

webhook_url=$1
api_key=${2:-}
repo=scarolan/harness-gha-demo
cd "$(dirname "$0")/.."

case "$webhook_url" in
  https://scdemo.harness.io/*triggerIdentifier=github_actions*) ;;
  *) echo "That doesn't look like trigger github_actions's webhook URL: $webhook_url" >&2; exit 1 ;;
esac

tofu -chdir=infra output -raw har_token >/dev/null 2>&1 || {
  echo "No token in infra/ state. Apply it first: tofu -chdir=infra init && tofu -chdir=infra apply" >&2
  exit 1
}

gh secret set HAR_USERNAME --repo "$repo" --body harness
tofu -chdir=infra output -raw har_token | gh secret set HAR_TOKEN --repo "$repo"
printf '%s' "$webhook_url" | gh secret set HARNESS_WEBHOOK_URL --repo "$repo"
if [ "$api_key" = "--api-key" ]; then
  tofu -chdir=infra output -raw har_token | gh secret set HARNESS_API_KEY --repo "$repo"
fi
gh secret list --repo "$repo"
