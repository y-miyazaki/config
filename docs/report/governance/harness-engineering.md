# Harness Engineering

This document defines the enforcement architecture that ensures developers automatically comply with coding standards, security policies, and operational conventions — without requiring prior knowledge of the rules.

For language-specific toolchain details, see:

- [Harness Engineering: Go](harness-engineering-go.md)
- [Harness Engineering: Terraform](harness-engineering-terraform.md)

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | リポジトリ実装との差分を修正: common pre-commit hooks に semgrep / ghalint / prettier / mkdocs / renovate-config-validator を追記し、配布設定に存在しない pretty-format-json を削除。commitlint は `pre-commit install --hook-type commit-msg` は実行されるが `.pre-commit-config*.yaml` の commitlint フックがコメントアウトされている (opt-in) ことを明記。Layer 1 の instructions 配置パスを `.apm/packages/<package>/.apm/instructions/` に修正。Layer 4 に `ci-security` / `ci-sast` / `ci-terraform` / `ci-apm-audit` / `ci-renovate-validate` / `ci-nodejs` / `ci-go-mutation` を追記。Pending の `apm audit --ci` を、reusable workflow `ci-apm-audit.yaml` (drift 検査は `check_drift` で opt-in、既定 off) の現状に更新し、APM v1.0.0 (2026-12-18) の評価を追記。リポジトリ定義と APM v1.0.0 リリースノートで確認。未検証: APM v1.0.0 での drift 誤検知の解消有無 |
| 2026-06-23 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |

## Overview

Harness engineering is the practice of embedding rule enforcement into the development workflow infrastructure so that compliance is structural rather than behavioral. The goal: **a developer — whether using an AI agent or writing code manually — still produces compliant code without reading the coding standards**.

This is achieved through a 6-layer enforcement architecture where each layer catches violations that the previous layer missed or that the developer bypassed. Layers 1–2 apply only to AI-assisted development; for manual development, Layer 3 (pre-commit) is the first enforcement point.

## Enforcement Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│  Local Development Loop                                         │
│                                                                 │
│  Developer writes code                                          │
│          │                                                      │
│          ▼                                                      │
│  Layer 1: Agent Instructions  ← Guides AI code generation       │
│  (instructions.md / steering)   (AI-assisted only)              │
│          ▼                                                      │
│  Layer 2: Agent Hooks         ← Auto-format + validate          │
│  (PostToolUse / Stop)           (AI-assisted only)              │
│          ▼                                                      │
│  Layer 3: pre-commit          ← Block non-compliant commits     │
│  (commit-msg + pre-commit)      (all developers)                │
│                                                                 │
└──────────────────────────┬──────────────────────────────────────┘
                           │ push
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│  Remote Verification                                            │
│                                                                 │
│  Layer 4: CI                  ← Block non-compliant merges      │
│  (GitHub Actions reusable)                                      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│  Async / Infrastructure (independent lifecycle)                  │
│                                                                 │
│  Layer 5: Renovate            ← Automated dependency governance │
│  (Shared policy presets)        Triggers CI on update PRs       │
│                                                                 │
│  Layer 6: Setup Automation    ← Ensures layers 1-3 are active   │
│  (devcontainer lifecycle)       Runs on creation and start      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## Layer 1: Agent Instructions

Instructions (`.apm/packages/<package>/.apm/instructions/*.instructions.md`) define coding rules that AI agents follow during code generation. APM (Agent Package Manager) distributes these instruction files and hooks to each project. These are soft controls — they guide but cannot enforce.

**Role**: Reduce violations at the point of generation. Complemented by review skills that provide structured assessment.

## Layer 2: Agent Hooks

Hooks execute automatically during AI agent operation. Three trigger points:

- **UserPromptSubmit** — runs when the user submits a prompt (secret detection with gitleaks)
- **PostToolUse** — runs after the agent writes/edits a file (auto-formatting)
- **Stop** — runs when the agent completes a task (validation gate)

**Prompt secret detection**: Claude Code (`UserPromptSubmit`) and Cursor (`beforeSubmitPrompt`) block the prompt so it never reaches the model. Copilot (`userPromptSubmitted`) cannot block or rewrite the prompt from config-file hooks (output is dropped), so the hook only warns. A detected secret should be treated as exposed and rotated. Only rule IDs and line numbers are reported, never the matched value.

**Multi-agent support**: Each hook script detects the active agent (Claude Code, Copilot CLI, Cursor, Kiro CLI, VS Code, Antigravity) from stdin JSON and responds in the expected format. Hook JSON definitions are packaged per-target (`common-hooks-claude`, `common-hooks-copilot`, `common-hooks-cursor`).

## Layer 3: pre-commit

pre-commit hooks run at commit time. Two hook types are installed:

- **pre-commit** — runs on staged files before commit
- **commit-msg** — validates commit message format (the hook type is installed, but the commitlint hook entry is commented out in the distributed `.pre-commit-config*.yaml`; enable it per repository)

### Common pre-commit hooks

| Category       | Hooks                                                                                    |
| -------------- | ---------------------------------------------------------------------------------------- |
| General        | check-added-large-files, check-merge-conflict, end-of-file-fixer, trailing-whitespace    |
| Secrets        | detect-secrets, detect-aws-credentials, detect-private-key, gitleaks                     |
| SAST           | semgrep (`--config auto --error`)                                                        |
| Shell          | shellcheck, shfmt                                                                        |
| GitHub Actions | actionlint, ghalint, zizmor                                                              |
| Markdown       | markdownlint-cli2 (--fix), markdown-link-check, mkdocs build --strict (base config only) |
| Formatting     | prettier (`--write`)                                                                     |
| JSON/YAML/TOML | check-json, check-yaml, check-toml, check-xml                                            |
| Renovate       | renovate-config-validator (`--strict`, including `renovate/*.json` presets)              |

### commit-msg hooks

| Hook       | Purpose                                                                                                                                    |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| commitlint | Enforces Conventional Commits format (`type(scope): subject`). Commented out by default in `.pre-commit-config*.yaml`; uncomment to enable |

**commitlint configuration** (`.commitlintrc.yaml`):

- Extends `@commitlint/config-conventional`
- Allowed types: `build`, `chore`, `ci`, `docs`, `feat`, `fix`, `perf`, `refactor`, `revert`, `style`, `test`
- Header max length: 100 characters
- Subject must start lowercase

## Layer 4: CI (GitHub Actions)

Reusable workflows enforce standards on push/PR regardless of local setup. See language-specific documents for workflow details.

| Workflow                          | Language                                                           |
| --------------------------------- | ------------------------------------------------------------------ |
| `ci-go.yaml`                      | [Go](harness-engineering-go.md)                                    |
| `ci-go-mutation.yaml`             | [Go](harness-engineering-go.md) (opt-in)                           |
| `ci-aws-terraform.yaml`           | [Terraform](harness-engineering-terraform.md)                      |
| `ci-terraform.yaml`               | [Terraform](harness-engineering-terraform.md) (no AWS credentials) |
| `ci-nodejs.yaml`                  | Node.js                                                            |
| `ci-security.yaml`                | Common (Trivy + SBOM + dependency review)                          |
| `ci-sast.yaml`                    | Common (CodeQL + Semgrep)                                          |
| `ci-github-actions-workflow.yaml` | Common                                                             |
| `ci-markdown.yaml`                | Common                                                             |
| `ci-shell-script.yaml`            | Common                                                             |
| `ci-renovate-validate.yaml`       | Common (Renovate config)                                           |
| `ci-apm-audit.yaml`               | Common (`apm install --frozen` + `apm audit --ci`)                 |

## Layer 5: Renovate

Shared Renovate presets automate dependency governance.

| Policy                | Effect                                                                              |
| --------------------- | ----------------------------------------------------------------------------------- |
| Patch automerge       | Go modules, npm, aqua, mise patches merge automatically                             |
| Minimum release age   | 7 days before adoption (supply-chain risk reduction)                                |
| Tool version grouping | golangci-lint, terraform, tflint, trivy updates are grouped across mise + CI inputs |
| Vulnerability alerts  | OSV alerts with `security` label                                                    |

## Layer 6: Setup Automation

The scripts under `env/common/scripts/` run as devcontainer lifecycle commands (`onCreateCommand` → `updateContentCommand` → `postCreateCommand` → `postStartCommand`, shared steps in `lib/init_steps.sh`) and ensure all enforcement layers are active. `updateContentCommand` (`update_content.sh`) runs the tool steps below except the index; `postStartCommand` (`post_start.sh`) runs the index on every start:

| Step                                        | Effect                                                                                                                                                                                                                 |
| ------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `mise trust + install`                      | Installs pinned tool versions (Go, Terraform, linters, etc.) and sets the pinned node as the mise global node (pre-commit uses `language_version: system`)                                                             |
| `apm install --frozen`                      | Deploys instructions, hooks, skills, MCP servers                                                                                                                                                                       |
| `pre-commit install`                        | Activates pre-commit hooks                                                                                                                                                                                             |
| `pre-commit install --hook-type commit-msg` | Activates commitlint                                                                                                                                                                                                   |
| codebase-memory-mcp index                   | Indexes the repository; falls back to one project per git-tracked top-level directory when the root is refused as too broad (path depth below 2, for example `/workspace`)                                             |
| Claude Code plugins                         | Installs the marketplaces and plugins listed in `env/common/claude_plugins.txt` at user scope during `postCreateCommand` (marketplaces pinned with `#<ref>`, re-added when the ref changes); a failed entry only warns |

**Result**: A developer who opens the devcontainer has all enforcement layers active without any manual setup.

## Design Decisions

| Decision                                            | Rationale                                                                                                                                                    |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| gitleaks in Agent hooks despite pre-commit coverage | Provides immediate feedback during AI-assisted development before commit time.                                                                               |
| commitlint via pre-commit only (no Agent hook)      | Commit timing is identical; adding an Agent hook provides no additional coverage.                                                                            |
| Shared lint configs in repository (not APM)         | APM distributes agent-related files only. `.golangci.yaml`, `.tflint.hcl`, `trivy.yaml` are distributed via `install.sh` (`--type go` / `--type terraform`). |

## Known Gaps and Future Direction

### Lint config drift across repositories

APM distributes agent instructions and hooks but cannot distribute lint config files (`.golangci.yaml`, `.tflint.hcl`, `trivy.yaml`) because they are not agent-specific. These files are distributed via an install script (`install.sh`) that consumer projects run to bootstrap shared configs.

**Current mitigation**: Install scripts copy configs on first setup; Renovate presets group tool version updates so all projects receive version bumps together. However, rule configuration changes (e.g., enabling a new linter) require re-running the install script or manual propagation.

**Planned approach**: Adopt a repository-files-sync GitHub Action to push config changes from this distribution source to consumer repositories via automated PRs. This preserves project autonomy (PRs can be reviewed) while preventing silent drift.

### Tool version single source of truth

All layers (Agent Hooks, pre-commit, CI) resolve tool binaries from the same source: `mise.toml` pins versions, `mise install` provisions them in the devcontainer, and all hooks execute within that environment. AI agents running inside the devcontainer use the same `PATH`-resolved binaries. CI workflows pin versions via `mise.toml` or explicit action inputs that Renovate keeps in sync. No separate tool registry exists for agent environments.

### Escape hatch governance

This document defines enforcement architecture, not operational policy. Bypass mechanisms (`--no-verify`, `nolint` directives, `[skip ci]`) are governed by the team's code review process: PRs that bypass enforcement layers require explicit reviewer approval, and CI logs record which checks were skipped. Detailed audit trail requirements are out of scope for this architecture document.

## Pending Items

| Item                                        | Status  | Rationale for deferral                                                                                                                                                                                                                                                                                                                                                                          |
| ------------------------------------------- | ------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Lint config sync (repository-files-sync)    | Pending | Install scripts handle bootstrap; automated ongoing sync not yet implemented                                                                                                                                                                                                                                                                                                                    |
| `apm audit --ci` drift check in consumer CI | Partial | `ci-apm-audit.yaml` runs `apm install --frozen` + `apm audit --ci`, but drift detection is opt-in (`check_drift`, default `false`) because repositories add hooks/skills outside strict APM drift parity. APM v1.0.0 (2026-12-18) extends `--ci` (AGENTS.md staleness, marketplace dependencies, hash-mirror drift); re-evaluate enabling `check_drift` after upgrading from the pinned v0.40.1 |
