# GitHub Workflows Design

Design principles for Reusable Workflows and Composite Actions distributed from this repository.

## Distribution Model

This repository serves as a **distribution source**. Consumer repositories reference components remotely:

| Component           | Reference Method                                           |
| ------------------- | ---------------------------------------------------------- |
| Reusable Workflow   | `uses: y-miyazaki/config/.github/workflows/<name>@<sha>`   |
| Composite Action    | `uses: y-miyazaki/config/.github/actions/<name>@<sha>`     |
| APM Package (Skill) | `apm install` deploys to consumer's `.claude/skills/` etc. |
| Caller Workflow     | Consumer creates their own, using `example/` as template   |

## Design Principles

### Portability Rule

> If another repository can use it via remote reference without modification → put it in an action/workflow. If it depends on specific paths or scripts → inline it in the caller.

| Location                     | Rule                                                             |
| ---------------------------- | ---------------------------------------------------------------- |
| Reusable Workflow            | No domain-specific logic. Criteria passed via inputs from caller |
| Composite Action             | No dependency on specific scripts or repository-specific paths   |
| Caller Workflow (`example/`) | Domain-specific logic (detection scripts, criteria) lives here   |

### Prohibited External Dependencies

Reusable Workflows and Composite Actions **must not**:

- Hardcode APM target paths (`.agents/`, `.claude/`, `.codex/`, `.cursor/`, `.kiro/`)
- Directly reference consumer repository scripts (`scripts/`, `skills/`)
- Assume consumer directory structure

### Cross-Action References

Loop composites **must not** nest `uses:` between config actions. Shared logic belongs in `.github/actions/lib/`; see [.github/workflows/CLAUDE.md](https://github.com/y-miyazaki/config/blob/main/.github/workflows/CLAUDE.md#composition) (Composition, Path resolution).

Workflows call leaf composites via remote SHA pin:

```yaml
uses: y-miyazaki/config/.github/actions/loop-finalize@<sha> # v1.x.x
```

`uses: ./.github/actions/...` inside a composite step does not resolve in consumer repositories.

### Versioning

- Consumers reference via **full commit SHA** (ghalint policy compliance)
- Tags (`v1.4.6`) annotated in comments for readability
- Bump major version on breaking changes
- `ci-*` / `cd-*` reusables **must not** use `uses: ./.github/actions/...` — and `on-*` callers use the remote refs too; the maintainer bumps the remote SHA pins after release (see [.github/workflows/CLAUDE.md](https://github.com/y-miyazaki/config/blob/main/.github/workflows/CLAUDE.md#pins))

### Workflow Dependency Lockfiles (not adopted)

GitHub [workflow dependency lockfiles](https://docs.github.com/en/enterprise-cloud@latest/actions/concepts/security/workflow-dependency-lockfiles) (`.github/workflows/actions.lock`, written by the `gh actions-lock` extension) were evaluated in December 2026 and are **not adopted**: every workflow keeps full SHA pins.

- Reason: the lockfile pins the `uses:` in workflow steps and the actions those steps reach through composites (transitive dependencies). It does not pin job-level reusable workflow calls (`jobs.<id>.uses`), local `./` actions, or container images, and a composite's own `action.yml` cannot carry a lockfile, so its `uses:` steps keep full SHA pins. Adopting it therefore means two pin styles in one repository: version tags plus lockfile for steps, full SHAs for reusable calls and composites. In a distributed `ci-*` / `cd-*` workflow that is both, and a release tag would also have to point at composite refs that exist only after the tag does (see `scripts/self/ci/pin_config_actions_lock.sh`).
- Upstream: [gh-actions-lock #179](https://github.com/github/gh-actions-lock/issues/179) (lock reusable workflow calls; the maintainer plans a CLI SHA pin without a lockfile entry), [#183](https://github.com/github/gh-actions-lock/issues/183) (composite actions) and [#313](https://github.com/github/gh-actions-lock/issues/313) (floating refs) are open.
- Revisit when: reusable workflow calls can be locked or pinned by `gh actions-lock`, so one mechanism covers every `uses:`.
- Kept for a later adoption: `scripts/self/ci/pin_config_actions_lock.sh` (moves workflow refs to a release tag and re-pins the lockfile; not part of this repository's release) and the mise task `install-extension` (`env/common/scripts/install_extension.sh`, installs `gh-aw` and the pinned `gh-actions-lock` extension; mise cannot install gh extensions as tools).
- Linters: ghalint (1.6.0 and later) and zizmor (1.32.0 and later) already skip actions that a lockfile locks (release notes of both tools), so adopting it needs no ignore entries.

## Secrets Design

### Unified Token Pattern

Instead of separate secrets per engine, use a single `AGENT_TOKEN`. The action internally maps it to the engine-specific environment variable:

```yaml
# Caller passes one secret
secrets:
  AGENT_TOKEN: ${{ secrets.AGENT_TOKEN }}
```

| Engine  | Internal Mapping       |
| ------- | ---------------------- |
| claude  | `ANTHROPIC_API_KEY`    |
| copilot | `COPILOT_GITHUB_TOKEN` |
| codex   | `OPENAI_API_KEY`       |
| cursor  | `CURSOR_API_KEY`       |

For the `copilot` engine, `AGENT_TOKEN` is a GitHub PAT that stays in the agent job and is not limited by job `permissions:`. Use a fine-grained PAT with only the Copilot Requests permission, so the agent session has no repository write access.

### GitHub Token Usage

| Purpose                   | Token                  | Rationale                                                    |
| ------------------------- | ---------------------- | ------------------------------------------------------------ |
| PR creation / state push  | `github.token`         | Least privilege. Sufficient when CI re-trigger is not needed |
| PR that should trigger CI | GitHub App Token / PAT | `GITHUB_TOKEN`-created PRs do not trigger other workflows    |

Note: At L3, `loop-finalize` enables auto-merge (`gh pr merge --auto --squash`) after PR creation. This requires branch protection rules with required status checks configured on the target branch.

### Composite action outputs vs GITHUB_ENV

| Channel                                  | Use for                                                           | Do not use for                                                                   |
| ---------------------------------------- | ----------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| `GITHUB_OUTPUT` → `steps.<id>.outputs.*` | Wiring **between** composite actions and workflow `with:` / `if:` | Secrets (passwords, tokens) — use masked `GITHUB_ENV` for downstream `run:` only |
| `GITHUB_ENV`                             | Shell environment for subsequent **`run:`** steps in the same job | Implicit cross-step contracts — readers cannot see which step set `env.DB_HOST`  |

Rules:

1. Composite actions **MUST** declare every value consumed by another action in `outputs` on `action.yml`.
2. Workflows **MUST** pass action inputs via `steps.<id>.outputs.<name>`, not `env.<NAME>` set by a prior action.
3. `GITHUB_ENV` **MAY** remain when a `run:` script needs shell variables (especially masked credentials).
4. Prefer `env:` on the `run:` step sourced from `steps.*.outputs` for non-secret values instead of job-wide `GITHUB_ENV` side effects.

## Input Design

### Passing configuration to reusable workflows

Thin callers pass fixed literals in `with:` (same pattern as `on-cd-mkdocs.yaml` and `on-loop-*.yaml` on `ci-loop-caller.yaml`).

**Loop callers:** `on-loop-*.yaml` pass configuration via `with:` on `ci-loop-caller.yaml` (no caller `env:`), matching `on-ci-*.yaml`. See [Loop Caller Reusable Workflow Design](loop-engineering/loop-caller-reusable-design.md) and [Loop Caller Inputs Reference](loop-engineering/workflows/loop-caller-inputs-reference.md).

## Authentication Pattern

Use `http.extraheader` for git push authentication (same pattern as `actions/checkout`):

```bash
git config http.https://github.com/.extraheader \
  "AUTHORIZATION: basic [REDACTED:Authorization header] 'x-access-token:[REDACTED:API key param]' "${TOKEN}" | base64 -w0)"
```

**Prohibited**: `url.insteadOf` pattern (token persists in plaintext in `.git/config`)

## Error Handling

### Failure diagnostics (loop actions)

When loop composite steps record failure metadata for run logs or action outputs, use the shared libraries under `.github/actions/lib/loop/` — see [.github/workflows/CLAUDE.md](https://github.com/y-miyazaki/config/blob/main/.github/workflows/CLAUDE.md#failure-diagnostics) (Failure diagnostics):

| Library                  | Role                                                                       |
| ------------------------ | -------------------------------------------------------------------------- |
| `redact.sh`              | Redact secrets/tokens before persistence                                   |
| `failure_record.sh`      | Record latest `failure_stage` / `failure_message` (`failure_record_write`) |
| `export_failure_diag.sh` | Export recorded diagnostics to `GITHUB_OUTPUT`                             |

`loop-execute` diagnostics go into `loop-finalize`, and `loop-finalize` outputs go into the `loop-run-log` JSONL entries. Do not duplicate redaction patterns or per-action export helpers. Do not write raw `git push`, `gh`, or CLI stderr into committed logs without redaction.

### jq Parse Errors

State files and budget files fail closed: a file that is not valid JSON is refused, because its counters or caps are unknown. Fall back on a `jq` error only when an empty value is safe, such as an optional display field:

```bash
VALUE=$(jq -r '.key // empty' file.json 2>/dev/null || true)
```

### Offline Fallback for zizmor

This is an exception to failing closed. When zizmor cannot reach the GitHub API, the `github-actions-validation` script reruns it with `--no-online-audits` and always logs a warning. The offline audits still have to pass, but the online audits are skipped for that run.

### Branch Name Validation

Always validate branch names received from external inputs. The one definition is `check_names_branch` in `.github/actions/lib/loop/check_names.sh`, which also rejects a leading `-` and `..`:

```bash
if ! check_names_branch "${BRANCH}"; then
  echo "::error::Invalid branch name: ${BRANCH}"
  exit 1
fi
```

### Push Retry

When a state push loses a race, `loop-finalize` (`lib/write_state.sh`) does not rebase. It fetches the state branch, resets to it, rebuilds the state change on that commit, and pushes again, up to `WRITE_STATE_MAX_RETRIES` times.

## CLI Engine Management

### Installation

`loop-install-cli` installs the npm-based CLIs into a local directory (`npm install --prefix <dir> --no-save`) and appends its bin directory to `GITHUB_PATH`, so steps call the CLI by name. No global install is required. The `cursor` engine uses the vendor installer.

### Version Resolution

- `agent_cli_version: latest` (default) → resolved via `npm view` to the actual version, with an "installed unpinned" warning
- An exact version (recommended; every `on-loop-*` caller of this repository) → installed as given. See [CLI version pinning](loop-engineering/workflows/loop-code-review-workflow-design.md#cli-version-pinning)
- Registry connection failure → step fails immediately (no fallback to stale value, ensures idempotency)
