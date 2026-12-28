# Getting Started with Lint Configs

Install shared lint configuration files and pre-commit hooks for your project. This tutorial takes approximately 2 minutes.

## Prerequisites

- `curl` installed
- A project repository with `git init` completed
- [prek](https://prek.j178.dev/) installed ([pre-commit](https://pre-commit.com/) reads the same configuration; replace `prek` with `pre-commit` in the commands)

## Goal

After completing this tutorial you will have:

1. Shared lint configs (`.golangci.yaml`, `ruff.toml` or `.tflint.hcl`, `trivy.yaml`, etc.) in your repository
2. A pre-commit configuration with its enabled hooks active (commitlint is included but commented out)

## Step 1: Run the Install Script

For Go projects:

```bash
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type go
```

For Python projects:

```bash
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type python
```

For Terraform projects:

```bash
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type terraform
```

Existing files are skipped (with `--type python`, `ruff.toml` is also skipped when the project has `.ruff.toml` or a `[tool.ruff]` table in `pyproject.toml`, even with `--force`). To overwrite with the latest configs:

```bash
bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type go --force
```

## Step 2: Activate pre-commit Hooks

```bash
prek install
```

To validate commit messages, uncomment the commitlint hook in `.pre-commit-config.yaml`, then run `prek install --hook-type commit-msg`.

For Terraform projects, also initialize providers and tflint:

```bash
terraform init
tflint --init
```

## Verification

```bash
# Verify hooks are installed
prek run --all-files
```

All checks should pass (or show only pre-existing issues in your code).

## Installed Files

| File                      | Purpose                              |
| ------------------------- | ------------------------------------ |
| `.pre-commit-config.yaml` | Pre-commit hook definitions          |
| `.golangci.yaml` (Go)     | golangci-lint configuration          |
| `.tflint.hcl` (Terraform) | tflint configuration                 |
| `ruff.toml` (Python)      | ruff lint and format configuration   |
| `trivy.yaml`              | Trivy security scanner configuration |
| `.markdownlint-cli2.yaml` | Markdown linting rules               |
| `.betterleaks.toml`       | Secret detection rules               |
| `.commitlintrc.yaml`      | Commit message format rules          |
| `.editorconfig`           | Editor formatting settings           |
| `.markdown-link-check.json` | Markdown link check configuration  |

## Next Steps

- Customize `.golangci.yaml` or `.tflint.hcl` for project-specific rules
- [Specification](../reference/specification.md) — For the full list of distributed configs
- [GitHub Actions](github-actions-getting-started.md) — To add CI workflows that enforce the same rules remotely
