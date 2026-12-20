# Harness Engineering: Terraform

Terraform-specific enforcement toolchain across the [harness engineering](harness-engineering.md) layers.

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | リポジトリ実装に合わせて更新: Layer 4 の trivy を `ci-aws-terraform.yaml` から `ci-security.yaml` へ移動 (2026-07-24 分離済み、`ci-aws-terraform.yaml` は fmt / validate / tflint / plan のみ)、認証情報不要の `ci-terraform.yaml` (2026-08-07 追加) を追記、pre-commit に terraform-docs (`terraform/` / `modules/` の README 生成) を追記。リポジトリの workflow / pre-commit 定義で確認。未検証項目なし |
| 2026-06-23 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                              |

## Layer-by-Layer Configuration

### Layer 1: Agent Instructions

| Package   | Instruction | Scope                                |
| --------- | ----------- | ------------------------------------ |
| terraform | terraform   | `**/*.tf`, `**/*.tfvars`, `**/*.hcl` |

### Layer 2: Agent Hooks

| PostToolUse (auto-fix) | Stop (validation) |
| ---------------------- | ----------------- |
| terraform fmt          | tflint            |

### Layer 3: pre-commit

| Hook              | Behavior                                                  |
| ----------------- | --------------------------------------------------------- |
| terraform_fmt     | Format check on staged `.tf` files                        |
| terraform_tflint  | Lint with project `.tflint.hcl` config                    |
| terraform_trivy   | Security scan with project `trivy.yaml` config            |
| terraform-docs-go | Regenerates `README.md` under `terraform/` and `modules/` |

Distributed via `.pre-commit-config-terraform.yaml` (installed by `install.sh --type terraform`). All hooks are active — they require `terraform init` to have been run for full provider-aware checks.

### Layer 4: CI (`ci-aws-terraform.yaml`, `ci-terraform.yaml`, `ci-security.yaml`)

| Workflow                | Check                             | Purpose                                                                         |
| ----------------------- | --------------------------------- | ------------------------------------------------------------------------------- |
| `ci-aws-terraform.yaml` | terraform fmt                     | Formatting enforcement                                                          |
| `ci-aws-terraform.yaml` | terraform validate                | Configuration syntax and internal consistency                                   |
| `ci-aws-terraform.yaml` | tflint                            | Terraform-specific linting                                                      |
| `ci-aws-terraform.yaml` | terraform plan + tfcmt            | Plan output posted to PR for review (apply on push when `deploy=true`)          |
| `ci-terraform.yaml`     | terraform fmt / validate / tflint | Same static checks without AWS credentials or remote state                      |
| `ci-security.yaml`      | trivy (fs) + SBOM                 | Misconfiguration / secret / vulnerability / license scanning and CycloneDX SBOM |

**Key behaviors**:

- Terraform plan output is posted to PR via `tfcmt` for review
- Use `ci-terraform.yaml` for modules or repositories that cannot or should not assume AWS credentials in CI
- trivy runs in the shared `ci-security.yaml` (not in the Terraform workflows) and fails the job on HIGH/CRITICAL findings

### Layer 6: Setup Automation

| Step            | Effect                                               |
| --------------- | ---------------------------------------------------- |
| `tflint --init` | Initializes tflint plugins (provider-specific rules) |

## Coverage Matrix

Layers 1–2 apply only when development is AI-assisted. For manual development, Layer 3 (pre-commit) is the first enforcement point.

| Rule Category      | Agent Instructions |    Agent Hooks    | pre-commit |            CI            |
| ------------------ | :----------------: | :---------------: | :--------: | :----------------------: |
| Code formatting    |         ✓          | ✓ (terraform fmt) |     ✓      |            ✓             |
| Linting            |         ✓          |    ✓ (tflint)     |     ✓      |            ✓             |
| Security scanning  |         —          |         —         | ✓ (trivy)  | ✓ (trivy, `ci-security`) |
| Dependency updates |         —          |         —         |     —      |       ✓ (Renovate)       |

## Design Decisions

| Decision                                            | Rationale                                                                                                                               |
| --------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| Terraform pre-commit hooks require `terraform init` | Full provider-aware checks need initialized plugins. Projects run `terraform init` + `tflint --init` during setup.                      |
| tflint in Agent Hooks without `terraform init`      | Basic rules (naming, syntax, best practices) work without provider plugins. Provides immediate feedback during AI-assisted development. |
| Separate `.pre-commit-config-terraform.yaml`        | Distributed via `install.sh --type terraform`. All hooks active — unlike the base config which comments them out.                       |

## Known Gaps

### Provider-dependent checks without init

If a developer has not run `terraform init`, pre-commit hooks will fail for provider-specific rules (e.g., `aws_instance` attribute validation). Basic syntax and naming rules still pass. The devcontainer `update_content.sh` setup automation mitigates this by running `tflint --init` on devcontainer creation.

## Pending Items

| Item                                                          | Status   | Rationale for deferral                                                                        |
| ------------------------------------------------------------- | -------- | --------------------------------------------------------------------------------------------- |
| Terraform pre-commit structural skip (guard on `.terraform/`) | Deferred | Separate config file resolves the distribution issue; guard script is a future DX improvement |
