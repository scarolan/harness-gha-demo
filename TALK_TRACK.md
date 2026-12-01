# Talk track: GitHub Actions for CI, Harness for CD

**For:** a team that has standardized on GitHub and GitHub Actions and wants to know whether
Harness asks them to give that up. It doesn't. About 15 minutes, presenter driving.

**The one sentence:** GitHub Actions tells you the build works. Harness tells you the release
works, and undoes it by itself when it doesn't.

## Before you start

- Rancher Desktop running, delegate connected, prod live (approve the last run ahead of time)
- Tabs open: the GitHub repo, its Actions tab, the Harness pipeline, the dev page, the prod page
- `showcase.yaml` at `healthy: true`, with the next `version` in mind

## Act 1: "Your CI stays" (3 min)

- Show `.github/workflows/ci.yml`. It's an ordinary workflow: checkout, `go test`, a Docker
  build. Nothing in it is Harness-specific except the last ~15 lines, the handoff.
- Show the Actions secrets: a Harness service account token scoped to one registry, and the
  webhook URL. No personal credentials in GitHub.
- **Say:** "Harness meets your pipelines where they are. The contract is an image in a registry
  and a webhook call."

## Act 2: A good release (5 min)

- Change the app's name or color in `showcase.yaml` on github.com, bump `version`, commit.
- Actions run: tests, the build, **Hand off to Harness CD**. Open its summary: it links to the
  Harness run.
- In Harness: the first step says who built the image and from which commit. Then a canary:
  point at the dev page's pod strip, where one pod has the new version.
- Health checks pass, the rest roll out, and the run waits at **Approve for Production**. The
  approval message links back to the Actions run and the commit: one trail from commit to prod.
- Approve. Prod updates.

## Act 3: A bad release (5 min)

- Set `release.healthy: false`, bump `version`, commit.
- **Say:** "Every unit test passes. GitHub Actions has no reason to stop this, and it doesn't."
  The Actions run goes green.
- Harness's canary health check gets HTTP 503 on the first calls, fails the step, and the stage
  rolls back: canary deleted, the stable version untouched. In the pod strip, the canary appears
  marked ✕ and disappears.
- **Say:** "One pod, in dev, for a few seconds. Prod never saw it, nobody was paged, and nobody
  had to know how to roll back."
- Ship the fix (`healthy: true`, bump `version`) if there's time.

## Act 4: Where this goes (2 min)

- The same pipeline points at their clusters by swapping the infrastructure definition: EKS,
  AKS, GKE or on-prem, through a delegate inside their network.
- Things to add without touching their CI: OPA policy on every pipeline change, verification
  against their monitoring, feature flags for a release that needs a kill switch, and the
  Software Delivery Agent, which can author this pipeline from a prompt.
- If they later want Harness CI too, it's a stage in the same pipeline. Their call, not a
  prerequisite.

## Objections

| They say | Answer |
|---|---|
| "We just finished migrating to GitHub Actions." | Keep it. This demo uses an unmodified Actions workflow; Harness starts where the image lands |
| "Can't GitHub Actions deploy too?" | It can run `kubectl apply`. Canary analysis, automatic rollback, approvals with audit trail and policy on every deploy are what you'd build and maintain yourself |
| "What does GitHub need from Harness?" | One registry token and one webhook URL, both scoped to this pipeline. Harness needs read access to the repo for manifests |
| "Does Harness have to reach into GitHub?" | Only to read the deployment manifests. The build, the tests and the source stay in GitHub |
| "Our runners are self-hosted." | Nothing changes: the workflow only needs outbound HTTPS to the registry and the webhook |
