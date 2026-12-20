# Harness Engineering: Go

Go-specific enforcement toolchain across the [harness engineering](harness-engineering.md) layers.

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | リポジトリ実装に合わせて更新: Agent Hooks の Stop に `go test` (`go-test.json`) を追加、Trivy / SBOM / dependency review を `ci-go.yaml` から `ci-security.yaml` へ移動 (2026-07-24 分離済み)、`ci-go.yaml` の coverage threshold (opt-in、既定 0 = 無効) と `ci-go-mutation.yaml` (gremlins、2026-12-16 追加) を反映、Pending の Dependency review action を解消。リポジトリの workflow / hook 定義で確認。未検証項目なし |
| 2026-06-23 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                                              |

## Layer-by-Layer Configuration

### Layer 1: Agent Instructions

| Package | Instruction | Scope     |
| ------- | ----------- | --------- |
| go      | go          | `**/*.go` |

### Layer 2: Agent Hooks

| PostToolUse (auto-fix) | Stop (validation)        |
| ---------------------- | ------------------------ |
| —                      | golangci-lint, `go test` |

**Design principle**: golangci-lint covers Go formatting via its integrated formatters, so a separate `gofumpt` PostToolUse hook is unnecessary. The `go test` Stop hook tests only packages that contain changed Go files.

### Layer 3: pre-commit

| Hook          | Behavior                                |
| ------------- | --------------------------------------- |
| golangci-lint | Runs with `--fix` on staged `.go` files |

### Layer 4: CI (`ci-go.yaml`, `ci-security.yaml`, `ci-go-mutation.yaml`)

| Workflow              | Check                     | Purpose                                                                                                  |
| --------------------- | ------------------------- | -------------------------------------------------------------------------------------------------------- |
| `ci-go.yaml`          | go mod tidy               | Detect uncommitted dependency changes                                                                    |
| `ci-go.yaml`          | go test -race + coverage  | Run tests with race detector; optional coverage threshold (`coverage_threshold`, default `0` = disabled) |
| `ci-go.yaml`          | golangci-lint (reviewdog) | Inline PR comments for lint violations                                                                   |
| `ci-go.yaml`          | govulncheck               | Known vulnerability detection in dependencies                                                            |
| `ci-security.yaml`    | trivy (fs)                | Vulnerability / misconfig / secret / license scanning                                                    |
| `ci-security.yaml`    | SBOM (CycloneDX)          | Software bill of materials artifact                                                                      |
| `ci-security.yaml`    | dependency review         | PR dependency review (`fail-on-severity`, default `high`)                                                |
| `ci-go-mutation.yaml` | gremlins                  | Mutation testing of existing `go test` tests (thresholds default to `0` = report only)                   |

**Key behaviors**:

- Go lint uses `reviewdog` for inline PR comments on pull requests
- govulncheck generates artifacts and does not fail the job
- trivy runs in `ci-security.yaml` and fails the job on HIGH/CRITICAL findings; results are also uploaded as SARIF
- SBOM is generated and uploaded as artifact by `ci-security.yaml`
- License compliance is covered by trivy's `license` scanner
- Coverage and mutation thresholds are opt-in per caller (`warn` or `fail` mode)

### Layer 6: Setup Automation

No Go-specific init steps beyond `mise install` (which provisions Go and golangci-lint).

## Coverage Matrix

Layers 1–2 apply only when development is AI-assisted. For manual development, Layer 3 (pre-commit) is the first enforcement point.

| Rule Category          | Agent Instructions |    Agent Hooks    | pre-commit |            CI            |
| ---------------------- | :----------------: | :---------------: | :--------: | :----------------------: |
| Code formatting        |         ✓          | ✓ (golangci-lint) |     ✓      |            ✓             |
| Linting                |         ✓          |         ✓         |     ✓      |            ✓             |
| Tests                  |         ✓          |    ✓ (go test)    |     —      |  ✓ (go test, gremlins)   |
| Vulnerability scanning |         —          |         —         |     —      |  ✓ (govulncheck, trivy)  |
| License compliance     |         —          |         —         |     —      |        ✓ (trivy)         |
| Dependency updates     |         —          |         —         |     —      | ✓ (Renovate, dep review) |

## Design Decisions

| Decision                           | Rationale                                                                                                                                                                      |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Coverage threshold is opt-in (off) | Coverage percentage becomes the goal rather than test quality. Instructions guide toward 80%; `ci-go.yaml` exposes `coverage_threshold` / `coverage_mode` but defaults to off. |
| Trivy / SBOM in `ci-security.yaml` | Repository-level security scanning is language-agnostic, so it is shared by Go, Terraform and other stacks; `ci-go.yaml` keeps only Go-specific govulncheck.                   |
| No `depguard` in shared config     | Project package structures vary too much. Layer violation rules are project-specific.                                                                                          |
| No `go-arch-lint` in shared config | Overkill for Lambda/CLI; only useful for large layered services. Projects add it individually.                                                                                 |

## Pending Items

| Item           | Status      | Rationale for deferral                                       |
| -------------- | ----------- | ------------------------------------------------------------ |
| `go-arch-lint` | Per-project | Not suitable as shared harness; projects opt in individually |
