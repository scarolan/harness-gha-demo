# GitHub Actions for CI, Harness for CD

Keep the CI you have. This demo's code lives on GitHub and builds in **GitHub Actions**, and
**Harness** takes over from there: a canary to dev with health checks and automatic rollback,
a human approval, then production.

```
git push ─▶ GitHub Actions ─────────────────────────▶ Harness CD ──────────────────────────────────────────▶
            go test, multi-arch image build,           Dev: canary (1 pod) ─▶ health check ─▶ rolling ─▶ health check
            push to Harness Artifact Registry,              (any failure: canary delete + rollback, automatically)
            webhook call with the tag                  Approve for Production ─▶ Prod: rolling ─▶ health check
```

The app is the trading-desk ticker from the Harness Software Delivery Agent workshop. Its
`release.healthy: false` switch ships a build that passes every unit test and still fails in
production, which is the gap CI alone can't close.

| | |
|---|---|
| **Harness pipeline** | `GitHub Actions CI to Harness CD` (`gha_demo`), scdemo, `acme_corp/web_apps` |
| **Dev** | http://gha-demo-dev.localhost |
| **Prod** | http://gha-demo-prod.localhost |
| **Images** | `scdemo.harness.io/oci/gha-demo/showcase:gha-<run number>` |
| **Cluster** | Rancher Desktop on the presenter's laptop, through the `se-delegate` delegate |

The talk track is in [TALK_TRACK.md](TALK_TRACK.md).

## Run the demo

Before you present: Rancher Desktop is running, the delegate is connected (Project Settings →
Delegates), and the last run has been approved, so prod is live.

1. **A good release.** Edit `showcase.yaml` (name, accent color, emoji) and bump `version`.
   Commit to `main`, on github.com or with `git push`.
2. **GitHub Actions** runs: tests, build, push, and **Hand off to Harness CD**. The run summary
   links to the Harness run.
3. **Harness** canaries it into dev. Watch the pod strip at the bottom of the dev page: one
   pod picks up the new version first, then the rest follow.
4. **Approve** in Harness. The approval message links back to the GitHub Actions run and commit.
   Prod updates.
5. **A bad release.** Set `release.healthy: false`, bump `version`, commit. GitHub Actions is
   green (nothing in CI can tell), Harness's canary health check gets a 503, and the stage
   rolls itself back. Only the one canary pod ever ran the bad build, and prod was never touched.
6. Set `healthy: true` again, bump `version`, and commit to ship the fix.
7. **Policy.** In the pipeline studio, delete the **Approve for Production** stage and click
   **Save**. The save is refused by the account-level OPA policy `require_approval_before_prod`
   (policy set `account_pipeline_standards`). Discard the change.

A run can also start by hand (**Run** in Harness): give `image_tag` a tag that's already in the
registry, such as `gha-3`.

## What's in here

| Path | What it is |
|------|------------|
| `.github/workflows/ci.yml` | The CI: test, build and push to HAR, hand off to Harness |
| `.harness/` | The Harness pipeline, service, infrastructure (dev, prod) and webhook trigger, as applied |
| `infra/main.tf` | The `github_actions` service account and the token GitHub Actions pushes with |
| `infra/namespaces.yaml` | The `gha-demo-dev` and `gha-demo-prod` namespaces |
| `scripts/set-github-secrets.sh` | Copies the token and webhook URL into the repo's Actions secrets |
| `showcase.yaml` | The app's settings: the thing you change on stage |
| `main.go`, `internal/`, `web/` | The Go app, with unit tests next to each package |
| `deploy/` | The Kubernetes manifests and values Harness deploys |

App endpoints: `/` (the page), `/version`, `/health` (`503` when `release.healthy` is `false`),
and `/ready` (Kubernetes probes; always `200`, so a bad release still takes traffic and the
pipeline's health check is what catches it).

## Set it up from scratch

Every step is idempotent. The Harness entities live in scdemo's shared `web_apps` project, next
to the other demos, under identifiers of their own.

1. **Namespaces:** `kubectl apply -f infra/namespaces.yaml`
2. **Registry:** `harness create registry gha-demo --org acme_corp --project web_apps --package-type DOCKER`
   (needs `harness install plugin har`)
3. **Harness entities**, in this order:
   ```bash
   S="--org acme_corp --project web_apps"
   harness create service gha_showcase -f .harness/service.yaml $S
   harness create infrastructure -f .harness/infra-dev.yaml $S
   harness create infrastructure -f .harness/infra-prod.yaml $S
   harness create pipeline gha_demo -f .harness/pipeline.yaml $S
   harness create trigger gha_demo -f .harness/trigger.yaml $S
   ```
   Use `update` instead of `create` to change one that exists.
4. **CI identity:** with a scdemo PAT in `HARNESS_PLATFORM_API_KEY`,
   `tofu -chdir=infra init && tofu -chdir=infra apply`
5. **GitHub secrets:** `./scripts/set-github-secrets.sh '<webhook URL>'`. The URL is on the
   `github_actions` trigger in Harness (Triggers → the trigger → copy its webhook URL).
6. **First run:** push to `main`, or run the workflow by hand (Actions → CI → Run workflow).

## Gotchas

- **Policies on save.** Three policy sets are evaluated on every save of this pipeline, all
  inherited and none defined in this repo: account `account_pipeline_standards` (errors,
  including the prod-approval rule), org `org_deployment_governance` (a security-scan
  *warning*, so every normal save shows one), and project `web_apps_deployment_standards`
  (rollback steps, warning). Do the policy beat in the UI: `harness update pipeline` prints
  "Updated" even when a policy refuses the save.
- **Where things are recorded.** The account Audit Trail records configuration changes
  (pipeline, policy, service, environment, trigger, connector). A refused save isn't in it,
  since nothing changed: find it under Governance → Evaluations. Runs and approvals aren't
  in scdemo's Audit Trail either (none in the last 7 days of `gha_demo` runs). Show those
  on the execution itself.

- **Architecture.** GitHub's runners are x86 and a Mac's Rancher Desktop is arm64. The
  Dockerfile cross-compiles the Go binary for each platform, so the multi-arch build needs no
  QEMU and takes about as long as a single one.
- **The tag travels with the trigger.** The service's tag is `<+pipeline.variables.image_tag>`,
  which the trigger fills from the webhook body's `image_tag`. A manual run asks for it.
- **The webhook URL isn't a secret.** It's built from public identifiers (account, org,
  project, pipeline, trigger), so it's stored as one only to keep it out of the workflow file.
  What stops a stranger starting a deploy is webhook authorization: with it on, the call needs
  the `X-Api-Key` header (`webhook_auth=true` in `infra/`, `--api-key` in the secrets script).
  The worst a stranger can do without it is redeploy a tag that's already in the registry, and
  that still stops at the approval before prod.
- **The pipeline runs on the laptop's delegate** (`delegateSelectors: se-delegate`). Its health
  checks call the Service's cluster DNS name, which only resolves inside that cluster.
- **Keep `harness.io/track: stable`** in the Deployment's selector. A canary adds it to the
  stable Deployment, and a selector can't change once the Deployment exists.

## Run it locally (optional)

```bash
go test ./...
go run .            # http://localhost:8080
```
