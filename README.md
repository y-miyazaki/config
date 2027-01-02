# Configurations for AI Agent Tooling, GitHub Actions, and Renovate

Shared configuration packages for AI agent tooling, GitHub Actions workflows, and Renovate policy reuse.

**[Documentation](https://y-miyazaki.github.io/config/)** · **[APM Tutorial](https://y-miyazaki.github.io/config/tutorials/apm-getting-started/)** · **[GitHub Actions Tutorial](https://y-miyazaki.github.io/config/tutorials/github-actions-getting-started/)** · **[Renovate Tutorial](https://y-miyazaki.github.io/config/tutorials/renovate-getting-started/)**

---

This repository is a shared configuration distribution source. No application code — only reusable packages, workflows, and presets.

## Key Features

- **APM Packages** — AI agent-related configuration files (MCP servers, hooks, instructions, skills) distributed as composable packages for Claude, Copilot, and Cursor.
- **Reusable GitHub Actions Workflows** — Shared CI/CD workflows callable via `workflow_call` from any repository.
- **Renovate Presets** — Shared dependency update policy for consistent Renovate configuration.
- **Multi-Agent Support** — Packages target Claude Code, GitHub Copilot CLI, and Cursor with agent-specific hook formats.

## Quick Start

### Prerequisites

- [mise](https://mise.jdx.dev/) (or install tools listed in `mise.toml` manually)
- [APM CLI](https://github.com/microsoft/apm)

### Install

```sh
apm install y-miyazaki/config#<commit SHA> --target copilot # v1.x.y
```

> **Note:** Packages that include hooks run commands on your machine. Always pin a ref (`#<commit SHA>`, with the release in a comment as `# v1.x.y`) instead of installing the default branch, review the hooks before the first install, and commit the lock file so later installs use `apm install --frozen`.

Other targets:

```sh
apm install y-miyazaki/config#<commit SHA> --target claude # v1.x.y
apm install y-miyazaki/config#<commit SHA> --target cursor # v1.x.y
apm install y-miyazaki/config#<commit SHA> --target all # v1.x.y
```

For existing projects with `apm.yml`:

```sh
apm install --frozen
```

## Documentation

Full documentation is hosted at **<https://y-miyazaki.github.io/config/>**.

| Category    | Link                                                                                                                                                                                                                                                              |
| ----------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Tutorials   | [APM](https://y-miyazaki.github.io/config/tutorials/apm-getting-started/) · [GitHub Actions](https://y-miyazaki.github.io/config/tutorials/github-actions-getting-started/) · [Renovate](https://y-miyazaki.github.io/config/tutorials/renovate-getting-started/) |
| How-To      | [Migrate Renamed Names](docs/how-to/migrate-renamed-names.md), [Troubleshooting](https://y-miyazaki.github.io/config/how-to/troubleshooting/)                                                                                                                     |
| Reference   | [Specification](https://y-miyazaki.github.io/config/reference/specification/)                                                                                                                                                                                     |
| Explanation | [Architecture](https://y-miyazaki.github.io/config/explanation/architecture/)                                                                                                                                                                                     |

## APM

APM distributes AI agent-related configuration files as packages. Each package bundles MCP servers, hooks, instructions, and skills appropriate for its domain.

| Package               | Description                                                                  |
| --------------------- | ---------------------------------------------------------------------------- |
| common                | Forge-neutral review, markdown, docs-creator, shared MCP                     |
| repo-maintenance      | Changelog, docs sync, CI repair, refactor, skill tuning, tech-debt, test-gap |
| github                | GitHub Issues/PRs (`gh`) and GitHub MCP                                      |
| github-actions        | GitHub Actions workflow review and validation                                |
| loop                  | Generic loop checker (`loop-verifier`)                                       |
| aws                   | AWS development                                                              |
| terraform             | Terraform development (cloud-agnostic)                                       |
| terraform-aws         | Terraform AWS-specific rules (use with terraform)                            |
| go                    | Go development                                                               |
| html                  | Generated HTML checks in a browser (Playwright MCP)                          |
| python                | Python development (ruff, pytest)                                            |
| shell-script          | Shell script development                                                     |
| common-hooks-\*       | Common hooks (markdown, GitHub Actions, secrets, format)                     |
| go-hooks-\*           | Go hooks (golangci-lint, go test)                                            |
| python-hooks-\*       | Python hooks (ruff check, ruff format, pytest)                               |
| terraform-hooks-\*    | Terraform hooks (terraform fmt, tflint)                                      |
| shell-script-hooks-\* | Shell script hooks (shellcheck, shfmt)                                       |

Hooks are split per agent target (`*` is `claude`, `copilot`, or `cursor`); install the suffix that matches your agent.

### Review gate (`common-hooks-*`)

The `review-gate` Stop hook asks for a code review when the working tree changed. It hashes the whole git diff plus untracked files (only the file list in the message skips generated and agent-managed paths, so a change to those paths can also ask again) and keeps the hash per session: a hash it has not reported yet asks for a review, the same hash means it was already reported and the agent may stop. In Claude Code, launching a review of the whole diff (the review command as a skill or typed) records the hash and resets the request count, so the gate stays silent until the tree changes again. Only the launch is seen, not the result; a review limited to a path or PR, one with `--fix` and a review subagent are not recorded. Like the other Stop hooks, the gate stays silent while subagents or workflows run and asks at the stop after they finish. The reason tells the agent to finish without a second review when the diff was already reviewed in the session (for example by an automatic review tool). It fails open: a missing `jq`/`git` or an error lets the agent stop. Review requests without a recorded review in between are bounded (`REVIEW_GATE_MAX_PROMPTS`; a value that is not a positive number means 3).

The block reason also leaves the review depth to the agent: a light review for a small follow-up to a diff already reviewed in the session, deeper for new logic or risky changes.

Set these environment variables (for example in `containerEnv` of `devcontainer.json`) to adjust it. An empty shared variable keeps the default; the one exception is a per-agent `REVIEW_GATE_MODEL_<AGENT>` (see below).

| Variable                                             | Effect                                                                                                                                                                  |
| ---------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `REVIEW_GATE_DISABLED=1`                             | Turn the gate off                                                                                                                                                       |
| `REVIEW_GATE_COMMAND`, `REVIEW_GATE_COMMAND_<AGENT>` | Review command named in the block reason (default `/code-review`; `/review` for Copilot CLI and Cursor)                                                                 |
| `REVIEW_GATE_MODEL`, `REVIEW_GATE_MODEL_<AGENT>`     | Model the review should use, named in the block reason (advisory, not verified; empty asks for a model different from the session's and leaves the choice to the agent) |
| `REVIEW_GATE_MAX_PROMPTS`                            | Review requests without a recorded review in between before the gate lets the agent stop (default 3)                                                                    |
| `HOOK_BLOCK_LIMIT`                                   | Times the same working-tree state is reported before the gate lets it pass (default 1 for this hook)                                                                    |

`<AGENT>` is `CLAUDE`, `COPILOT` or `CURSOR`; the per-agent value wins over the shared one, and a set-but-empty `REVIEW_GATE_MODEL_<AGENT>` stops naming a model for that agent (the agent then chooses a different model itself), while an empty `REVIEW_GATE_COMMAND_<AGENT>` falls back to the shared or default command.

For detailed package contents (MCP servers, hooks, skills, instructions), see the [Specification](https://y-miyazaki.github.io/config/reference/specification/).

### Individual Packages

Pin each package to a commit SHA (`# v1.x.y` in a comment records the release).

```sh
apm install y-miyazaki/config/.apm/packages/common#<commit SHA>
apm install y-miyazaki/config/.apm/packages/repo-maintenance#<commit SHA>
apm install y-miyazaki/config/.apm/packages/github#<commit SHA>
apm install y-miyazaki/config/.apm/packages/github-actions#<commit SHA>
apm install y-miyazaki/config/.apm/packages/loop#<commit SHA>
apm install y-miyazaki/config/.apm/packages/aws#<commit SHA>
apm install y-miyazaki/config/.apm/packages/terraform#<commit SHA>
apm install y-miyazaki/config/.apm/packages/terraform-aws#<commit SHA>
apm install y-miyazaki/config/.apm/packages/go#<commit SHA>
apm install y-miyazaki/config/.apm/packages/html#<commit SHA>
apm install y-miyazaki/config/.apm/packages/python#<commit SHA>
apm install y-miyazaki/config/.apm/packages/shell-script#<commit SHA>
apm install y-miyazaki/config/.apm/packages/common-hooks-claude#<commit SHA>
apm install y-miyazaki/config/.apm/packages/common-hooks-copilot#<commit SHA>
apm install y-miyazaki/config/.apm/packages/common-hooks-cursor#<commit SHA>
apm install y-miyazaki/config/.apm/packages/go-hooks-claude#<commit SHA>
apm install y-miyazaki/config/.apm/packages/go-hooks-copilot#<commit SHA>
apm install y-miyazaki/config/.apm/packages/go-hooks-cursor#<commit SHA>
apm install y-miyazaki/config/.apm/packages/python-hooks-claude#<commit SHA>
apm install y-miyazaki/config/.apm/packages/python-hooks-copilot#<commit SHA>
apm install y-miyazaki/config/.apm/packages/python-hooks-cursor#<commit SHA>
apm install y-miyazaki/config/.apm/packages/terraform-hooks-claude#<commit SHA>
apm install y-miyazaki/config/.apm/packages/terraform-hooks-copilot#<commit SHA>
apm install y-miyazaki/config/.apm/packages/terraform-hooks-cursor#<commit SHA>
apm install y-miyazaki/config/.apm/packages/shell-script-hooks-claude#<commit SHA>
apm install y-miyazaki/config/.apm/packages/shell-script-hooks-copilot#<commit SHA>
apm install y-miyazaki/config/.apm/packages/shell-script-hooks-cursor#<commit SHA>
```

## Lint Configs

Shared lint configuration files (`.golangci.yaml`, `ruff.toml`, `.tflint.hcl`, `trivy.yaml`, etc.) for consumer projects. Install with one command:

```sh
# Go projects
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type go

# Python projects
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type python

# Terraform projects
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type terraform
```

Existing files are not overwritten. With `--type python`, `ruff.toml` is also left out when the project already has its own ruff configuration (`.ruff.toml`, or a `[tool.ruff]` table in `pyproject.toml`), because the installed file would override a `[tool.ruff]` table and be ignored next to a `.ruff.toml`. To force overwrite with the latest configs:

```sh
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type go --force
```

## GitHub Actions

Reusable workflows in `.github/workflows/` that you call from your own repository with `workflow_call`. Each file starts with a description and usage comment that lists its inputs and secrets.

```yaml
jobs:
  markdown:
    uses: y-miyazaki/config/.github/workflows/ci-markdown.yaml@main
```

> **Note:** `@main` follows every change on `main`. For production use, pin the commit SHA with a version comment (`@<commit SHA> # v1.x.y`).

Files named `on-*.yaml` are this repository's own triggers (push, schedule, and so on) and are not meant to be called from other repositories.

### CI workflows (`ci-*`)

| Workflow                           | Description                                                                                                     |
| ---------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| `ci-markdown`                      | Markdown lint with markdownlint-cli2 and markdown-link-check                                                    |
| `ci-shell-script`                  | shellcheck, shfmt, bash syntax and shebang checks, Bats/ShellSpec discovery                                     |
| `ci-go`                            | Go tests, golangci-lint, govulncheck, an optional coverage threshold (warn or fail), and opt-in Codecov upload  |
| `ci-go-mutation`                   | Go mutation testing with gremlins (warn or fail on a test-efficacy threshold)                                   |
| `ci-python`                        | Python lint and tests: ruff check/format and pytest (Python, pytest and ruff versions as inputs)                |
| `ci-python-mutation`               | Python mutation testing with cosmic-ray (warn or fail on a test-efficacy threshold)                             |
| `ci-nodejs`                        | Node.js install, test, and audit for every `package.json` found in each workspace                               |
| `ci-terraform`                     | `terraform fmt`, `validate`, and tflint without AWS credentials                                                 |
| `ci-aws-terraform`                 | Terraform fmt, validate, tflint, plan, and optional apply (`deploy: true`) with AWS credentials                 |
| `ci-aws-ecs`                       | ECS jsonnet format check and ecspresso verify per service                                                       |
| `ci-github-actions-workflow`       | Workflow lint and security checks with actionlint, ghalint, and zizmor                                          |
| `ci-sast`                          | Static application security testing with CodeQL and Semgrep                                                     |
| `ci-security`                      | Trivy filesystem scan, CycloneDX SBOM generation, and PR dependency review                                      |
| `ci-renovate-validate`             | `renovate-config-validator --strict` on Renovate configs and shared presets                                     |
| `ci-apm-audit`                     | `apm install` with the pinned APM CLI, then `apm audit`                                                         |
| `ci-vscode-extensions-audit`       | Scan pinned VS Code extensions from `devcontainer.json` and `.vscode/extensions.json`                           |
| `ci-claude-plugins-update-pins`    | Update pinned Claude Code plugin marketplaces (commit SHA plus tag) in the listed files and open a pull request |
| `ci-vscode-extensions-update-pins` | Update pinned VS Code extensions in the listed (or standard) JSON files and open a pull request                 |
| `ci-mise-update-lock`              | Update `mise.lock` and auto-commit through a GitHub App                                                         |
| `ci-apm-update-lock`               | Update `apm.lock.yaml` with `apm install --no-frozen` and auto-commit through a GitHub App                      |
| `ci-aqua-update-checksum`          | Update `aqua-checksums.json` and auto-commit through a GitHub App                                               |
| `ci-loop-agent`                    | Run a loop agent (L1, L2, L3) and finalize its result                                                           |
| `ci-loop-caller`                   | Shared detect → execute → record-skip job graph for loop callers (`target_scope`: branch/PR or entity)          |

### CD workflows (`cd-*`)

| Workflow                                    | Description                                                              |
| ------------------------------------------- | ------------------------------------------------------------------------ |
| `cd-aws-terraform`                          | Terraform init, plan, and apply; optional guard and Slack failure notice |
| `cd-aws-ecs`                                | Validate jsonnet and run ecspresso verify/deploy for ECS services        |
| `cd-aws-go-registry`                        | Build Go application Docker images and push them to Amazon ECR           |
| `cd-aws-resources`                          | Generate AWS resource outputs and upload them as a zip artifact          |
| `cd-aws-batch-schedules`                    | Generate AWS Batch schedules with absc and upload them as an artifact    |
| `cd-aws-schemaspy`                          | Generate database documentation with SchemaSpy                           |
| `cd-aws-service-control`                    | Unified entry point that dispatches to the service-control workflows     |
| `cd-aws-service-control-ec2`                | Start or stop EC2 instances                                              |
| `cd-aws-service-control-ecs-service`        | Start or stop ECS services                                               |
| `cd-aws-service-control-ecs-scheduled-task` | Enable or disable EventBridge schedules for ECS tasks                    |
| `cd-aws-service-control-rds-cluster`        | Start or stop RDS clusters                                               |
| `cd-aws-service-control-redshift`           | Pause or resume Redshift clusters                                        |
| `cd-aws-service-control-batch`              | Enable or disable AWS Batch job queues                                   |
| `cd-go-releaser`                            | Build cross-platform binaries and create GitHub releases with GoReleaser |
| `cd-mkdocs`                                 | Build a MkDocs site and upload it as an artifact                         |
| `cd-github-pages`                           | Deploy an uploaded artifact to GitHub Pages                              |
| `cd-github-pages-multi`                     | Merge multiple artifacts into one site and deploy it to GitHub Pages     |

See the [GitHub Actions Tutorial](https://y-miyazaki.github.io/config/tutorials/github-actions-getting-started/) and the [workflow design notes](docs/explanation/github-workflows-design.md) for secrets, inputs, and versioning.

## Renovate

Shared dependency update policy presets in `renovate/`. Add to your `.github/renovate.json`:

```json
{
  "extends": ["github>y-miyazaki/config//renovate/default"]
}
```

> **Note:** Without a ref the preset follows `main`, so a change there alters your Renovate behavior (including automerge) on the next run. Pin it with a tag: `github>y-miyazaki/config//renovate/default#v1.x.y`.

### What `renovate/default.json` does

| Area                | Behavior                                                                                                                                                                                                                                                                                                                                                                    |
| ------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Base presets        | `config:recommended`, Docker image digest pinning, GitHub Actions SHA pinning, config migration, weekly lock file maintenance, aqua-renovate-config                                                                                                                                                                                                                         |
| Commits and labels  | Semantic commits with `chore` type, `renovate(<category>):` prefix, `dependencies` label plus a per-category label (`aqua`, `docker`, `github-actions`, `go`, `mise`, `npm`, `python`, `terraform`, `tflint`)                                                                                                                                                               |
| Safety              | `minimumReleaseAge` of 7 days with the `strict` internal checks filter, OSV vulnerability alerts, `security` label on vulnerability fix PRs                                                                                                                                                                                                                                 |
| Throughput          | Dependency Dashboard enabled, at most 10 concurrent PRs and branches, rebase when behind the base branch, timezone `Asia/Tokyo`                                                                                                                                                                                                                                             |
| Automerge           | Patch updates only for aqua, mise, npm, Python, Go modules (not the Go toolchain), and `actions/*`; `minor` and `patch` for aqua-registry; `pin` updates                                                                                                                                                                                                                    |
| Manual review       | Docker, GitHub Actions (except `actions/*` patch), Terraform, tflint plugins, Go toolchain `major`/`minor`, Dockerfile `digest`/`pin`, and all `digest`, `lockFileMaintenance`, and `replacement` updates are never automerged                                                                                                                                              |
| Terraform           | Provider updates refresh `.terraform.lock.hcl`; modules and providers are not grouped; weekly lock file maintenance. All `hashicorp/*` updates and Terraform lock file maintenance are temporarily suspended (see `renovate/README.md`)                                                                                                                                     |
| Cross-file grouping | One PR per tool across workflow inputs, `mise.toml`, Dockerfile, and pre-commit: actionlint, apm, aqua, betterleaks, cosmic-ray, ecschedule, ecspresso, ghalint, go-jsonnet, golangci-lint, goreleaser, govulncheck, gremlins, markdown-link-check, markdownlint-cli2, mise, node, pnpm, pytest, ruff, semgrep, shfmt, terraform, terraform-docs, tflint, trivy, uv, zizmor |

Related presets in the same directory add custom regex managers. Extend them separately when you need them:

| Preset                                    | Description                                                                                   |
| ----------------------------------------- | --------------------------------------------------------------------------------------------- |
| `renovate/github-actions-tool-version`    | Track tool-version inputs in GitHub Actions workflows                                         |
| `renovate/pre-commit-config-tool-version` | Track hook `rev` versions in `.pre-commit-config.yaml`                                        |
| `renovate/apm-mcp-version`                | Track MCP package versions in `.apm/packages/**/apm.yml`, `.mcp.json`, and `.cursor/mcp.json` |

See [renovate/README.md](renovate/README.md) for the full policy and the [Renovate Tutorial](https://y-miyazaki.github.io/config/tutorials/renovate-getting-started/).

## License

[Apache-2.0](LICENSE)
