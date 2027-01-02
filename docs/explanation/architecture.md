# Config Repository Architecture

This document describes the repository architecture, major component boundaries, and how shared assets are organized for distribution and reuse.

## Overview

The repository is organized as a distribution source for reusable AI agent settings, workflows, and validation utilities.

The architecture separates:

- metadata and entrypoints at repository root
- reusable package bundles under `.apm/packages/`
- execution and validation scripts under `scripts/`
- documentation and references under `docs/`

## Component Layout

### Root Layer

- `apm.yml`: top-level package metadata and dependency entrypoint
- `apm.lock.yaml`: deterministic lock state
- `.github/`: workflow and policy assets
- `renovate/`: shared Renovate presets

### Package Layer

- `.apm/packages/common/`: forge-neutral instructions and skills (review, markdown, docs-creator) and shared MCP (not GitHub)
- `.apm/packages/repo-maintenance/`: in-repo maintenance skills (`changelog`, `ci-sweeper`, `docs-updater`, `refactor`, `skill-tuner`, `tech-debt`, `test-gap`)
- `.apm/packages/github/`: GitHub Issue/PR skills and GitHub MCP (`github-issue-triage`, `github-issue-autofix`, `github-pr-review`, `github-pr-revise`, `github-pr-body`, `github-renovate-merge`)
- `.apm/packages/github-actions/`: GitHub Actions YAML review/validation skills and GHA instructions
- `.apm/packages/loop/`: generic loop checker skill (`loop-verifier`); callers pass `agent_checker_skill_name` to `loop-execute` — domain entry skills are not here
- `.apm/packages/common-hooks-*`: target-specific common hooks (9 hooks per target: Claude, Copilot, Cursor)
- `.apm/packages/aws/`: AWS-focused MCP integrations
- `.apm/packages/terraform/`: Terraform-focused integrations (1 MCP server, 1 instruction, 2 skills)
- `.apm/packages/terraform-hooks-*`: target-specific Terraform hooks (2 hooks per target: Claude, Copilot, Cursor)
- `.apm/packages/terraform-aws/`: AWS-specific Terraform instructions (no MCP server; install together with `terraform`)
- `.apm/packages/go/`: Go-focused instructions and skills (2 instructions, 2 skills)
- `.apm/packages/go-hooks-*`: target-specific Go hooks (2 hooks per target: Claude, Copilot, Cursor)
- `.apm/packages/html/`: browser MCP integration to check generated HTML (1 MCP server)
- `.apm/packages/python/`: Python-focused instructions and skills (2 instructions, 2 skills)
- `.apm/packages/python-hooks-*`: target-specific Python hooks (3 hooks per target: Claude, Copilot, Cursor)
- `.apm/packages/shell-script/`: shell-focused instructions and skills (2 instructions, 2 skills)
- `.apm/packages/shell-script-hooks-*`: target-specific shell script hooks (2 hooks per target: Claude, Copilot, Cursor)

Loop callers invoke skills by `agent_maker_skill_name` after `apm install` (`.agents/skills/<name>/`). Package membership is [Loop-Capable Skills](loop-engineering/loop-capable-skills.md). Platform design is [Loop Engineering](loop-engineering/index.md). Skill packaging rules are [APM Package Design Principles](apm-package-design.md).

Each package can be consumed independently through APM path-based dependencies.

> **Note:** Hooks packages are split per target because each AI agent uses a different hooks JSON format (event names, command keys, nesting structure). The hook scripts themselves are multi-agent aware and shared across targets.

### Execution Layer

- `scripts/`: validation, build, deploy, and helper commands
- `test/`: script and language-specific test assets
- `env/`: container and environment tooling

## Data and Control Flow

1. Consumers reference this repository (or a package path) from their APM config.
2. `apm install` resolves dependencies using `apm.yml` and `apm.lock.yaml`.
3. Package assets are materialized to target locations.
4. Hooks and instructions influence agent/runtime behavior in consumer repositories.

## Configuration Philosophy

APM packages distribute **configuration**. Tool execution rules differ by layer. The layer summary, consumer setup tiers, and skill validation rules are in [Config Repository Functional Specification](../reference/specification.md#configuration-philosophy).

This repository dogfoods the recommended tier for CI and local validation. Consumers on the minimal tier still receive working MCP and agent instructions; hooks become best-effort no-ops when tools are absent.

### MCP — Runtime Resolution

- Most MCP servers run through `npx` (Node.js) or `uvx` (Python via uv), with pinned package versions in `apm.yml` `args`. `aws-mcp` is a remote HTTP server, and the `codebase-memory-mcp` and `terraform-mcp-server` binaries must be on `PATH`.
- Pin versions in `apm.lock.yaml` for deterministic APM package resolution.
- **Optional binary MCP servers** (no npm/PyPI distribution, for example `codebase-memory-mcp`) require a separate consumer install or can be omitted.

### Hooks — Optional Enforcement

- Hooks are **not** a quality guarantee. They lint or format changed files when a native binary is on `PATH`.
- Most hook tools (`actionlint`, `golangci-lint`, `shellcheck`, `terraform`, `tflint`) are native binaries — not `npx`/`uvx` packages.
- When a tool is missing, hooks exit 0 so agent sessions are not blocked. Users may not notice enforcement was skipped unless the hook emits a stderr notice.
- Stop hooks block the agent at most `HOOK_BLOCK_LIMIT` times (default 2; `review_gate.sh` defaults to 1) per unchanged working-tree state. Each hook hashes the tracked diff and untracked file content and keeps the hash plus a report count per session and hook (session ID fields per agent: see [Tool Comparison Matrix (AI Agent Hooks)](../report/tool-comparison/tool-comparison-matrix-ai-agent-hooks.md)) under `${TMPDIR:-/tmp}/hook-state-<uid>/`. Once the count reaches the limit for the same hash, the hook exits 0 without running the tool. Any file change re-runs the tool, and a passing run clears the stored state. The shared decision (`is_blocked_state`) is the same text in every Stop hook and is controlled by variables the hook sets in `main`: `HOOK_BLOCK_LIMIT` per unchanged state, `HOOK_SESSION_LIMIT` (default 0, unlimited) per session across changing states. This keeps a failing check (for example a red test during test-first development) from blocking every stop, and the OS temp cleanup removes stale state.

Package authoring: [APM Package Design Principles](apm-package-design.md), companion rules (stem `agent-skills`, `instructions`), and [CLAUDE.md](https://github.com/y-miyazaki/config/blob/main/.apm/CLAUDE.md) (maintainer routing).

## Validation Model

Validation is layered to reduce drift:

- CI workflows for APM audit (`ci-apm-audit`), VS Code extension audit (`ci-vscode-extensions-audit`), markdown lint, GitHub Actions validation, and shell script checks
- package-level validation scripts under `scripts/`
- language/tool specific validation via instructions and skills
- CI-based checks for workflows and repository consistency

## Operational Constraints

- package paths and file names must remain stable for downstream consumers
- generated artifacts should remain in ignored temporary locations
- instruction and skill changes should be validated before release
