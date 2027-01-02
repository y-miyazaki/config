# Renovate Configuration Guide

This directory contains Renovate configuration files for dependency update automation and review policy.

- `default.json`: main Renovate policy for this repository
- `apm-mcp-version.json`: custom regex managers for MCP package versions in `.apm/packages/**/apm.yml` and the native MCP configs `.mcp.json` and `.cursor/mcp.json`
- `github-actions-tool-version.json`: custom regex managers for tool-version inputs in GitHub Actions workflows
- `pre-commit-config-tool-version.json`: custom regex managers for hook rev versions in `.pre-commit-config.yaml`

## Policy (Source of Truth)

This section defines the intended update policy first, independent from implementation details.

### Core Principles

- Prefer safety over speed for infrastructure/runtime-impacting updates.
- Allow automerge only for low-risk updates.
- Keep labeling rules and automerge rules separate for readability and easier policy changes.
- Use explicit exception rules when broad safe-update policies are overridden.
- Enforce minimum release age (7 days global, 3 days npm) to reduce supply chain risk.
- Use OSV vulnerability alerts for proactive vulnerability detection (experimental).

### Automerge Policy by Dependency Category

- Aqua packages (`aqua.yaml`): automerge up to `patch` only.
- Aqua registry (`aquaproj/aqua-registry`): automerge `minor` and `patch`.
- Docker (`dockerfile`, `docker-compose`): do not automerge by default.
- Docker `digest`/`pin`: manual review required (never automerge).
- GitHub Actions (`github-actions`): do not automerge by default.
- GitHub official actions (`actions/*`): automerge `patch` only.
- Go modules (`gomod`): automerge library `patch` only (exclude Go toolchain package `go`).
- Go toolchain (`go` package in `gomod`): do not automerge `major`/`minor`.
- mise (`mise.toml`): automerge `patch` only.
- npm: automerge `patch` only.
- Python packages (`poetry`, `pip_requirements`, `pipenv`): automerge library `patch` only.
- Terraform (`terraform`, `terraform-version`): do not automerge.
- tflint plugins (`terraform-linters/tflint-ruleset-aws`): do not automerge.
- Shared safe update type (`pin`): automerge allowed unless explicitly overridden by a stricter rule. `digest`, `lockFileMaintenance` and `replacement` are reviewed manually.

### Labeling Policy by Dependency Category

- Aqua: `aqua`
- Docker: `docker`
- GitHub Actions: `github-actions`
- Go modules: `go`
- mise: `mise`
- npm: `npm`
- Python: `python`
- Terraform: `terraform`
- tflint plugins: `tflint`
- Cross-file grouped tools: `actionlint`, `apm`, `aqua`, `ecspresso`, `ecschedule`, `betterleaks`, `cosmic-ray`, `golangci-lint`, `goreleaser`, `ghalint`, `go-jsonnet`, `govulncheck`, `gremlins`, `markdown-link-check`, `markdownlint-cli2`, `mise`, `node`, `pnpm`, `pytest`, `ruff`, `semgrep`, `shfmt`, `terraform`, `terraform-docs`, `tflint`, `trivy`, `uv`, `zizmor`
- Automerged updates: `automerge`
- Baseline for dependency PRs: `dependencies`

## Global Behavior (`default.json`)

- Base labels: `dependencies`
- Dependency dashboard: enabled
- Concurrency limits: `prConcurrentLimit=10`, `branchConcurrentLimit=10`
- Rebase policy: `behind-base-branch`
- Version range strategy: `replace`
- Minimum release age: `7 days` (global), `3 days` for npm via `security:minimumReleaseAgeNpm` preset
- Internal checks filter: `strict` (branches/PRs are not created until minimumReleaseAge passes)
- OSV vulnerability alerts: enabled (⚠️ experimental feature — may be changed or removed by Renovate)
- Vulnerability alerts: `security` label added to vulnerability fix PRs
- Lock file maintenance: enabled with schedule `before 4am on monday`

## Dependency Rules by Category

### Aqua (`aqua.yaml`)

- Label all updates with `aqua`
- Automerge patch updates only
- Commit prefix: `renovate(aqua):`

### Aqua Registry (`aquaproj/aqua-registry`)

- Label all updates with `aqua`
- Automerge minor and patch updates
- Commit prefix: `renovate(aqua):`

### Docker (`dockerfile`, `docker-compose`)

- Label updates with `docker`
- Default: no automerge
- `digest` and `pin` updates: manual review required (explicitly no automerge)

#### ECR Pull-Through Cache and `minimumReleaseAge`

The `minimumReleaseAge` feature can only retrieve the `releaseTimestamp` directly from the Docker Hub registry. If you reference Docker Hub images via an ECR pull-through cache, `minimumReleaseAge` will not function by default.

To resolve this, you can configure `registryAliases` in each repository's `renovate.json` as follows:

```json
{
  "registryAliases": {
    "<account-id>.dkr.ecr.<region>.amazonaws.com/dockerhub": "docker.io"
  }
}
```

Reference: Verifying if minimumReleaseAge applies to images via ECR pull-through cache in Renovate (DevelopersIO)

### GitHub Actions (`github-actions` manager)

- Label updates with `github-actions`
- Default: no automerge
- Official actions (`actions/*`) patch updates are automerged
- Commit prefixes:
  - `renovate(github-actions):` (general)
  - `renovate(github-actions-official):` (official actions patch)

### Go Modules (`gomod`)

- Label all updates with `go`
- Go toolchain (`go`) major/minor updates require review (no automerge)
- Non-toolchain patch updates are automerged
- Post-update: `gomodTidy` and `gomodUpdateImportPaths` (auto-updates import paths on major version bumps)
- Commit prefix: `renovate(go):`

### mise (`mise.toml`)

- Label all updates with `mise`
- Automerge patch updates only
- Lockfile updates disabled for `npm:` packages (Node.js unavailable in Renovate environment; lockfile is updated by `on-ci-mise-update-lock` workflow)
- Commit prefix: `renovate(mise):`

### npm (`npm`)

- Label all updates with `npm`
- Automerge patch updates only
- Commit prefix: `renovate(npm):`
- Post-update: `npmDedupe` (deduplicates `package-lock.json`)

### Python (`poetry`, `pip_requirements`, `pipenv`)

- Label all updates with `python`
- Automerge patch updates only (all three managers)
- Commit prefix: `renovate(python):`

### Terraform (`terraform`, `terraform-version`)

- Label updates with `terraform`
- No automerge
- `.terraform.lock.hcl` is updated natively by the `terraform` manager together with provider updates (no `postUpdateOptions` entry exists for it)
- Provider updates (`terraform-provider` datasource): scoped to `**/*.tf`, `**/*.tfvars`, and `**/.terraform.lock.hcl`
- Lock file maintenance (`lockFileMaintenance`): weekly refresh of provider hashes in `.terraform.lock.hcl` (via `:maintainLockFilesWeekly` preset)
- Terraform modules and providers are not grouped: each dependency gets its own PR because modules differ in function
- Terraform CLI (`hashicorp/terraform` via GitHub Actions / mise) is grouped separately from the Terraform provider (`matchDatasources: ["!terraform-provider"]`)

### Temporary Suspension of `hashicorp/*` Updates

Status: **suspended** (since 2026-12-09).

- Why: HashiCorp repositories were compromised on 2026-12-05 (advisory HCSEC-2026-64). HashiCorp verified its published releases and found no evidence that the signing keys were exfiltrated (bulletin of 2026-12-15), but it has not withdrawn its advice to avoid automated upgrades or announced that normal releases have resumed (checked 2026-12-28). Until then, automatic update PRs could bring in a tampered provider, action, or CLI binary.
- What is stopped: all `hashicorp/**`, `aqua:hashicorp/**`, `github.com/hashicorp/**` and `go:github.com/hashicorp/**` packages, such as the `hashicorp/aws` and `hashicorp/awscc` providers, `hashicorp/setup-terraform`, and the Terraform CLI (`hashicorp/terraform`, `aqua:hashicorp/terraform`). Lock file maintenance for `.terraform.lock.hcl` is also stopped, because it can refresh provider versions within the constraints.
- Where: the last two rules in `packageRules` of `default.json`. Every repository that extends `renovate/default` is affected. Repositories that use Dependabot have an `ignore` entry for `hashicorp/*` in `.github/dependabot.yml` (`terraform` and `github-actions` ecosystems).
- When to resume: both conditions are met.
  1. HashiCorp withdraws the advice to avoid automated upgrades, or announces that normal releases have resumed. Check the [HCSEC-2026-64 bulletin](https://discuss.hashicorp.com/t/hcsec-2026-64-security-update-regarding-hashicorp-ci-systems-updated-december-17-2026/78844).
  2. A release published after that announcement has been out for at least 7 days with no reported problem.
- How to resume: delete the two rules from `default.json` and the `hashicorp/*` `ignore` entries from every `dependabot.yml`, then remove this section.

### tflint Plugins (`terraform-linters/tflint-ruleset-aws`)

- Label updates with `tflint`
- No automerge
- Commit prefix: `renovate(tflint):`

### Cross-File Grouping Rules

Tools that appear in GitHub Actions workflow inputs (`github-actions-tool-version.json`), mise (`mise.toml`), and/or pre-commit (`pre-commit-config-tool-version.json`) are grouped into a single PR per tool using `groupName`. This avoids version drift between CI, local development, and pre-commit hooks.

The mise version of `env/common/Dockerfile` and of `env/example/claude/setup.sh` (the copy of the cloud environment setup script) is updated in the same `mise` group. Merging the PR does not change the claude.ai environment: paste the updated `setup.sh` there.

| Group         | GitHub Actions input package                 | mise package                    | pre-commit package             |
| ------------- | -------------------------------------------- | ------------------------------- | ------------------------------ |
| apm           | `microsoft/apm` (`apm_version`)              | `github:microsoft/apm`          | —                              |
| ecspresso     | `kayac/ecspresso`                            | `aqua:kayac/ecspresso`          | —                              |
| ecschedule    | `Songmu/ecschedule`                          | `aqua:Songmu/ecschedule`        | —                              |
| golangci-lint | `golangci/golangci-lint`                     | `aqua:golangci/golangci-lint`   | —                              |
| goreleaser    | `goreleaser/goreleaser`                      | `aqua:goreleaser/goreleaser`    | —                              |
| mise          | `jdx/mise` (workflow input + Dockerfile ARG) | —                               | —                              |
| pytest        | `pytest` (pypi)                              | `pipx:pytest`                   | —                              |
| ruff          | `ruff` (pypi)                                | `aqua:astral-sh/ruff`           | —                              |
| semgrep       | `semgrep` (pypi)                             | `pipx:semgrep`                  | `semgrep/pre-commit`           |
| terraform     | `hashicorp/terraform`                        | `aqua:hashicorp/terraform`      | —                              |
| tflint        | `terraform-linters/tflint`                   | `aqua:terraform-linters/tflint` | —                              |
| trivy         | `aquasecurity/trivy`                         | `aqua:aquasecurity/trivy`       | —                              |
| zizmor        | `zizmorcore/zizmor`                          | `aqua:zizmorcore/zizmor`        | `zizmorcore/zizmor-pre-commit` |

Each group rule sets:

- `groupName`: tool name (used as the branch/PR title group identifier)
- `matchPackageNames`: array of package names across managers
- `commitMessagePrefix`: `renovate(<tool>):`
- `addLabels`: tool-specific label

### Platform Automerge (prerequisite)

- The preset sets `platformAutomerge: false`: Renovate merges an automerge PR itself, after its own status checks pass. This works without any branch protection, but Renovate merges only when it sees passing status checks or check runs on the branch: a repository with no status check at all is never merged unless it sets `"ignoreTests": true`.
- A repository that wants GitHub's native auto-merge sets `"platformAutomerge": true` in its own Renovate config. Do this only when the target branch has required status checks (a ruleset or branch protection): GitHub auto-merge merges as soon as the required checks pass, and with none configured it merges immediately.

### Safe Update Types (cross-cutting)

- Only `pin` is marked as safe for automerge (the global `minimumReleaseAge` still applies); `digest`, `lockFileMaintenance`, and `replacement` are not, because Renovate cannot age `lockFileMaintenance` and a `digest` or `replacement` changes what runs without a reviewed release
- Label with `automerge`
- Note: Docker `digest`/`pin` is explicitly overridden to no automerge by a later rule

## GitHub Actions Tool Version Rules (`github-actions-tool-version.json`)

### Scope

- Uses `custom.regex` managers
- Targets workflow files under `.github/workflows/*.yml` and `.github/workflows/*.yaml`
- Targets composite action files under `.github/actions/` (node, pnpm, uv)
- Targets `env/common/Dockerfile` for mise version ARG
- Targets `mise.toml` for the pinned mkdocs pip packages
- Detects tool version inputs such as `terraform_version`, `go_version`, `golangci_lint_version`, `mise_version`, `renovate_version`, etc.

### Labels and Automerge

- Label all matched tool-version updates with `github-actions-tool-version`
- Automerge patch updates for `custom.regex` workflow tool dependencies
- Add `automerge` label to automerged updates

### Managed Tools

Enabled managers include:

- `jdx/mise` (workflow input + Dockerfile ARG)
- `kayac/ecspresso`
- `mkdocs-material` and `mdx-truly-sane-lists` (PyPI pins in workflow `pip_packages` inputs and the `mise.toml` mkdocs postinstall)
- `Songmu/ecschedule`
- `hashicorp/terraform`
- `terraform-linters/tflint`
- `zizmorcore/zizmor`
- `golangci/golangci-lint`
- `golang.org/x/vuln` (`go` datasource)
- `golang/go`
- `node` (`node_version` input of workflows and composite actions, `node-version` datasource)
- `pnpm` (`pnpm_version` and `pnpm_bootstrap_version` inputs with a version default, npm)
- `python` (`python_version` input, `python-version` datasource; only `X.Y.Z` defaults, so `3.x` is left alone)
- `pytest`
- `ruff` (`ruff_version` input, pypi)
- `cosmic-ray` (`cosmic_ray_version` input, pypi)
- `goreleaser/goreleaser`
- `koalaman/shellcheck`
- `semgrep`
- `aquaproj/aqua`
- `markdown-link-check`
- `renovate`
- `aquasecurity/trivy`
- `astral-sh/uv`

### Checksum-Coupled Tools

One manager covers every `<tool>_checksum` workflow input except the JARs in [SchemaSpy JARs](#schemaspy-jars). It uses the `github-release-attachments` datasource, which finds the asset by its current checksum, downloads the same asset of the new release, and updates `<tool>_version`, `<tool>_checksum` and the comment URL in one pull request. These updates are never automerged: the checksum is computed from the new asset, so it does not prove that the release is trustworthy.

A new tool needs no Renovate change when its input follows this form (checked by `test/bats/github-actions/workflow-tool-checksum.bats`):

- `<tool>_checksum` has a `# To get checksum: curl ... "https://github.com/<owner>/<repo>/releases/download/<tag>/<asset>"` comment
- `<tool>_version` comes after it, and its default equals `<tag>` (with the `v` when the tag has one)
- An asset name that contains the version is written with `{version}` in the comment, and the install step sets `strip_v_prefix: "true"` when the asset name has no `v`

To update the same pins by hand, run `bash scripts/self/ci/update_tool_checksums.sh`.

### SchemaSpy JARs

The versions of the JDBC drivers and the AWS SDK are in the `*_version` input defaults of `cd-aws-schemaspy.yaml` and in `scripts/db/lib/pinned_download.sh`. The repo-local managers in `.github/renovate.json` update both in one pull request (group `schemaspy-jars`), but Renovate cannot compute the SHA-256 of a Maven artifact. The pull request therefore fails `test/bats/github-actions/tool-version-alignment.bats` until the digests are updated. `on-ci-schemaspy-update-checksum` does this on the Renovate branch: it runs `scripts/self/ci/update_jar_checksums.sh` and commits the result. If that workflow fails, run the script on the branch and push the result yourself. Review the release before merging: the digest is computed from the downloaded JAR and does not prove that the release is genuine.

The group reads versions from Google's mirror of Maven Central (`registryUrls`), because Maven Central answers 429 to the hosted Renovate app. If any lookup in the repository fails, Renovate skips every grouped branch and lists it under `Errored` in the Dependency Dashboard, so fix the failed lookup first when unrelated groups are listed there.

## APM MCP Version Rules (`apm-mcp-version.json`)

### Scope

- Uses `custom.regex` managers
- Detects pinned MCP package versions in `npx` (`package@X.Y.Z`) and `uvx` (`package==X.Y.Z`) args
- Also updates the same pins in the native MCP configs `.mcp.json` and `.cursor/mcp.json`, so an update PR changes both together (APM keeps a native entry that differs from `apm.yml` and fails `apm install`; an identical entry passes)

### Labels and Automerge

- Label all matched updates with `apm-mcp`
- Automerge patch updates
- Add `automerge` label to automerged updates
- Commit prefix: `renovate(apm-mcp):`

### Managed Packages

npm (`datasource: npm`):

- `@playwright/mcp`
- `@upstash/context7-mcp`

PyPI (`datasource: pypi`):

- `mcp-server-fetch`
- `mcp-compressor`
- `mcp-proxy`
- `awslabs.aws-pricing-mcp-server`

## Pre-commit Config Tool Version Rules (`pre-commit-config-tool-version.json`)

### Scope

- Uses `custom.regex` managers
- Targets `.pre-commit-config.yaml` and its variants `.pre-commit-config-*.yaml` (for example `-go`, `-python`, `-terraform`)
- Detects `rev:` values for each remote repository hook
- Every managed tool matches both the tag form (`rev: vX.Y.Z`) and the frozen form (`rev: <sha> # frozen: vX.Y.Z`, SHA pin). The configs use the frozen form; end the line with `# pragma: allowlist secret` or the `betterleaks` hook flags the SHA

### Labels and Automerge

- Label all matched updates with `pre-commit-config-tool-version`
- Automerge patch updates (base policy; a consuming repository can override it in its own `packageRules`)
- Add `automerge` label to automerged updates
- Commit prefix: `renovate(pre-commit-config-tool-version):`

### Managed Tools

- `pre-commit/pre-commit-hooks`
- `betterleaks/betterleaks`
- `semgrep/pre-commit`
- `zizmorcore/zizmor-pre-commit`
- `DavidAnson/markdownlint-cli2`
- `tcort/markdown-link-check`
- `google/go-jsonnet`
- `sqlfluff/sqlfluff`
- `antonbabenko/pre-commit-terraform`
- `terraform-docs/terraform-docs`
- `renovatebot/pre-commit-hooks` (`renovate-config-validator`; `rev` has no `v` prefix)

## Maintenance Notes

When updating rule behavior:

1. Keep base labeling rules and automerge rules separate where possible.
2. Document any exception rules that intentionally override broad safe-update policies.
3. Re-validate JSON syntax after edits.

## Troubleshooting

### WARN: Package lookup failures for y-miyazaki/config

Symptom:

- Renovate logs warnings like `Could not determine new digest for update (github-tags package y-miyazaki/config)`.
- Warning often appears after converting caller workflows (`on-*.yaml`) to remote reusable workflow references.

Typical cause:

- In this repository, using remote self-reference for reusable workflows, such as:
  - `uses: y-miyazaki/config/.github/workflows/<workflow>.yaml@<sha>`
- This can trigger digest/tag lookup behavior for `y-miyazaki/config` and cause lookup failures.

Recommended approach for this repository:

- Keep remote SHA pins (bumped by `scripts/self/ci/pin_config_actions.sh`) and disable `y-miyazaki/config` for the `github-actions` manager in `.github/renovate.json`.
- Keep action references as needed by policy (remote SHA pinning is acceptable).

Why this works:

- Renovate no longer looks up the self-repository pins, so the warnings stop.
- Action update behavior remains available where remote action refs are intentionally managed.

Quick checks:

1. Confirm workflow syntax remains valid (if installed):
   - `actionlint`

### Renovate stops updating a branch after CI commits to it

Symptom:

- The Dependency Dashboard lists updates under `PR Edited (Blocked)`, stating they were manually edited.
- Affected branches stop receiving new versions even though newer releases exist.
- The tip commit of each affected branch comes from a CI bot rather than from Renovate.

Typical cause:

- A workflow triggered by `push` commits back onto the Renovate branch. A lockfile refresh workflow is the common case, because the Renovate commit itself changes the manifest that triggers it.
- Renovate's branch-modified check collects both the author and the committer email of every commit between the base branch and the branch head. Any email it does not recognize marks the branch as modified, and Renovate then leaves that branch alone.
- The commit author may still be `renovate[bot]` while the committer is the CI bot, so the block is easy to miss when reading commit logs.

Recommended approach:

- Set `gitIgnoredAuthors` in the consuming repository's own Renovate configuration (for example `.github/renovate.json`), listing the committer email that the CI bot uses.
- Keep `gitIgnoredAuthors` as a top-level option; Renovate ignores it inside `packageRules`.
- These presets do not set `gitIgnoredAuthors`, because the bot identity differs per repository.

Quick checks:

1. Read the committer email on an affected branch:
   - `gh api "repos/<owner>/<repo>/commits?sha=<branch>&per_page=1" --jq '.[0].commit.committer.email'`
2. After the configuration change merges, re-create the blocked branches from the Dependency Dashboard checkboxes. Renovate caches the modified-branch result per branch commit, so existing branches may stay blocked until they are rebuilt.

## References

- [Renovate Configuration Options](https://docs.renovatebot.com/configuration-options/)
- [Minimum Release Age](https://docs.renovatebot.com/key-concepts/minimum-release-age/)
- [Automerge](https://docs.renovatebot.com/key-concepts/automerge/)
- [Supported Managers](https://docs.renovatebot.com/modules/manager/)
- [Config Presets](https://docs.renovatebot.com/presets-config/)
- [postUpdateOptions](https://docs.renovatebot.com/configuration-options/#postupdateoptions)
- [OSV Vulnerability Alerts](https://docs.renovatebot.com/configuration-options/#osvvulnerabilityalerts)
