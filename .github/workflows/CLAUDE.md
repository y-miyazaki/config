# CLAUDE.md

Behavioral rules for `.github/workflows/**` and `.github/actions/**`. This repository is a **distribution source** — consumers pin workflows and composites by commit SHA.

Design background: [GitHub Workflows Design](../../docs/explanation/github-workflows-design.md). Contracts: [Specification](../../docs/reference/specification.md).

---

## Docs sync (MUST)

Before changing code here, find the docs that describe it and update them in the same change (see Document sync in `AGENTS.md`).

| Changed code                                               | Docs to find and update                                                                                                                                                                                                                                          |
| ---------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| New reusable `ci-*.yaml` / `cd-*.yaml`                     | `README.md` workflow table, `on-<name>.yaml` caller, `example/on-<name>.yaml`, and a Renovate rule in `renovate/` for every pinned-version input                                                                                                                 |
| `.github/workflows/*.yaml`                                 | Paths in the file's header `# References:`                                                                                                                                                                                                                       |
| `.github/actions/<name>/` (action.yml and its `lib/`)      | Paths in that `action.yml` header `# References:`                                                                                                                                                                                                                |
| `.github/actions/lib/loop/` (shared, no header of its own) | `docs/explanation/loop-engineering/loop-engineering-design.md`, `docs/explanation/loop-engineering/multi-branch-loops-design.md` (trusted ref, state snapshot) and the `References` of every `loop-*` action that sources it; rules: `.github/actions/CLAUDE.md` |

When a change alters what the header states (called-by workflows, design rules, dependencies, references), update the header in the same change.

---

## Pins

| Rule                                         | Requirement                                                                                                                                                                                                                                                           |
| -------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Config components                            | **MUST** use a full commit SHA (`uses: org/repo/.github/...@<sha> # vX.Y.Z`). Tags and branches are forbidden.                                                                                                                                                        |
| Third-party actions                          | **MUST** pin by full SHA; annotate upstream version in a comment when known.                                                                                                                                                                                          |
| Consumer copies (`example/`, external repos) | **MUST** use remote SHA pins only.                                                                                                                                                                                                                                    |
| Reusable workflows (`ci-*`, `cd-*`)          | **MUST NOT** use `uses: ./.github/actions/...` or `uses: ./.github/workflows/...`. Consumers fetch reusables remotely; local paths are not portable.                                                                                                                  |
| Dogfood (`on-*` workflows)                   | **MUST** call reusable workflows and composites remotely (`y-miyazaki/config/...@<sha> # vX.Y.Z`), never `./.github/...`: a release creates the tag and bumps the pins, so a local path adds nothing. Guarded by `test/bats/github-actions/workflow-local-refs.bats`. |
| Composite internals                          | **MUST NOT** use `uses: ./.github/actions/...` — unresolvable in consumer repositories.                                                                                                                                                                               |
| Release                                      | The maintainer bumps SHA pins in `ci-*`, `cd-*`, and `example/` after releasing a new or renamed action/workflow. Agents write the pins as above and **MUST NOT** report the not-yet-released pin gap.                                                                |

---

## Header format

Every `.github/workflows/*.yaml`, `example/*.yaml`, and `.github/actions/*/action.yml` file **MUST** open with this comment block immediately before `name:`, in the same style as shell script headers. All five sections are required; write `None` on the next line when a section does not apply. Checked by `test/bats/github-actions/workflow-header.bats` (workflows) and `test/bats/github-actions/action-header.bats` (composite actions). For a composite action, Kind is `Composite action`, Usage is the `uses:` line plus a `Called by:` line, and every `References` path must exist.

```yaml
#######################################
# Description:
#   <Kind> workflow: <title>
#   <details, optional extra lines>
#
# Usage:
#   <how it is called or triggered>
#
# Design Rules:
#   - <constraint>  (or `#   None`)
#
# Dependencies:
#   - <secrets, labels, permissions>  (or `#   None`)
#
# References:
#   - <design doc or spec path>  (or `#   None`)
#######################################
name: ...
```

| Section      | Requirement                                                                                                                          |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------ |
| Description  | **MUST**. First line is `<Kind> workflow: <title>` with Kind one of `Reusable`, `Loop`, `CI`, `CD`, `Manual`, `Platform`.            |
| Usage        | **MUST**. Reusable (`ci-*`, `cd-*`): the `uses:` line and the `with:` / `secrets:` contract. `on-*` and `example/`: `Runs on:` list. |
| Design Rules | **MUST**. Constraints a maintainer must not break (security model, concurrency, delivery contract).                                  |
| Dependencies | **MUST**. Required secrets, labels, permissions, external setup. List every `workflow_call` secret; `None` only when there are none. |
| References   | **MUST**. Design doc, spec, or inputs reference paths.                                                                               |

Sections appear in the order above, each `# Name:` heading followed by `#` indented lines (list items use `#   -`; `None` is plain text, not a list item). Keep one fact per line and no trailing prose outside a section.

---

## Composition

| Rule                          | Requirement                                                                                                                                                                                                    |
| ----------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Composite → composite         | **MUST NOT** call another config composite via `uses:` (local or remote). One action pin must stay self-contained.                                                                                             |
| Workflow → composite          | **MUST** call leaf composites via `uses:` only.                                                                                                                                                                |
| Workflow → `lib/run.sh`       | **MUST NOT** invoke action `lib/run.sh` from workflow YAML — bypasses the pin boundary.                                                                                                                        |
| Cross-action shared logic     | **MUST** live under `.github/actions/lib/<domain>/` (for example `lib/loop/`).                                                                                                                                 |
| Action-specific orchestration | **MUST** stay in that composite's own `lib/`.                                                                                                                                                                  |
| Sibling action scripts        | **MAY** call `${GITHUB_ACTION_PATH}/../<sibling-action>/lib/...` only for that sibling's owned behavior (for example CLI install). **MUST NOT** treat another composite's `lib/` as a shared contract library. |
| Portability                   | **MUST NOT** hardcode consumer paths (`scripts/`, `.agents/`, skill trees, APM install targets) inside reusables or composites.                                                                                |

Invoke shared or sibling scripts with `run:` + `bash`/`source`. Contexts are not expanded in `uses:`.

---

## Path resolution

`${GITHUB_ACTION_PATH}` (same as `${{ github.action_path }}` in composite `run:` steps) points to the **pinned action directory** in the runner's `_actions/` cache — not the caller's `GITHUB_WORKSPACE`.

| Caller                                  | Resolve shared lib as                                                  |
| --------------------------------------- | ---------------------------------------------------------------------- |
| Composite `action.yml` `run:` step      | `source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh"`                   |
| Entry script `<action>/lib/*.sh`        | `source "${SCRIPT_DIR}/internal/_init.sh"` (the only `source` line)    |
| Loader `<action>/lib/internal/_init.sh` | `source "${LIB_DIR}/../../../lib/<domain>/..."` (the only shared path) |

**MUST NOT** use `${GITHUB_WORKSPACE}/.github/actions/...` in paths meant to work when the action is consumed remotely.

### Loading shared libraries (MUST)

Checked by `test/bats/.github/actions/action_lib_layout.bats` and `test/bats/.github/actions/lib/loop/_all.bats`.

- Layout: an action's `lib/` directly holds only the files its `action.yml` runs or sources. Every other file (a sourced library, the loader `_init.sh`, a helper a script runs) lives in `<action>/lib/internal/`, so a file's place tells whether `action.yml` calls it. `action.yml` never references `lib/internal/`.
- Shared loader: a shared domain with several libraries (`.github/actions/lib/loop/`) has one loader, `_all.sh`, that declares every library of the domain in a-z order and sets `LOOP_ACTION_LIB_DIR`. A new library is added to `_all.sh` in the change that adds it.
- Action loader: every action whose scripts source anything has exactly one `lib/internal/_init.sh`. It loads the shared loader first (`_all.sh`, or the domain file when the domain has one library), then the action's own `lib/internal/` libraries in a-z order, and nothing else.
- An entry script (`lib/*.sh`) has one `source` line, `source "${SCRIPT_DIR}/internal/_init.sh"`. A script in `lib/internal/` that runs as a program (entry guard `BASH_SOURCE[0] == $0`) sources only its sibling `_init.sh`. An internal library sources nothing; `_init.sh` provides its dependencies. An action's Bats suite loads the action's `_init.sh` (and `_all.sh` for shared fixtures), never one internal or shared file. Exceptions: a shared library's own suite may load that library, and the suite of a script in `lib/internal/` that runs as a program loads that program.
- An action never loads another action's files. Logic two or more actions need lives in `.github/actions/lib/<domain>/` (see Composition); a file there that only one action uses (directly or through another shared file) moves to that action's `lib/`.
- A file that only sources others and has no functions of its own starts with `_` (`_all.sh`, `_init.sh`); `_` files are never run directly.
- `source` lines are in a-z order of the file name, shared loader first, so a missing line is easy to spot.

---

## Reusable workflows and secrets

| Surface                    | Non-secrets          | Credentials                                                |
| -------------------------- | -------------------- | ---------------------------------------------------------- |
| Reusable (`workflow_call`) | `with:` → `inputs.*` | `secrets:` only — declare under `on.workflow_call.secrets` |
| Composite action           | `with:` → `inputs.*` | `with:` string inputs (no `secrets:` pass-through)         |

Reusable workflow rules:

1. **MUST** declare stable callee secret names (`AGENT_TOKEN`, `BOT_APP_*`, `GITHUB_TOKEN`, …).
2. **MUST** require callers to pass an explicit `secrets:` map (enables name remapping).
3. **MUST NOT** use `secrets: inherit`.
4. **MUST NOT** pass tokens via `with:` on reusable workflows.
5. When a reusable job sets `environment:`, environment-scoped secrets override caller-passed secrets with the same name — callers relying on remapped repo secrets should leave `environment` empty unless the environment defines those names.

Loop callers pass configuration via `with:` on the reusable; avoid caller-level `env:` blocks for loop caller workflows.

### Input defaults and discovery (reusable portability)

Reusable workflows (`ci-*`, `cd-*`) are **distribution artifacts**. Their `inputs.*.default` values and embedded step logic **MUST** stay portable — do not bake in this repository's layout, agent install trees, or gitignore habits.

| Rule                     | Requirement                                                                                                                                                                                                            |
| ------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Path/glob/exclude inputs | **MUST** default to empty (`""`) or equivalent “no filter”. Callers (`on-*`, `example/`) pass repo-specific values via `with:`.                                                                                        |
| Consumer layout          | **MUST NOT** hardcode or default agent roots (`.agents/`, `.claude/`, `.codex/`, `.cursor/`, `.kiro/`), APM paths (`.apm/`, `apm_modules/`), `scripts/`, skill trees, or other consumer-only directories in reusables. |
| Gitignore assumptions    | **MUST NOT** default excludes for paths that are normally absent from checkout (`node_modules`, `vendor`, `.terraform`, …). If a caller checks them out, it configures exclusions explicitly.                          |
| Discovery/prune logic    | **MUST NOT** embed consumer-specific `find`/prune branches in reusable steps. Expose filters as inputs; keep step scripts generic.                                                                                     |
| Examples                 | **MAY** cite repo-specific examples in `description:` text only. **MUST NOT** encode those examples in `default:`.                                                                                                     |
| Allowed defaults         | Tool version pins, checksums, severity/level enums, and other **tool-contract** defaults that do not assume consumer directory layout.                                                                                 |

When reviewing or authoring a reusable workflow, ask: _“Would this default or branch surprise a consumer with a different repo layout?”_ If yes, move it to the caller.

File prefixes: `ci-*` / `cd-*` (reusable), `on-*` (event caller), `example/` (consumer template).

### Names carry the domain first (MUST)

Workflow files and composite action directories sit in one flat directory, so the name alone has to tell the domain. Put the domain (tool or subject) first, then the verb, then an optional object: `ci-aqua-update-checksum`, `ci-vscode-extensions-audit`, `loop-detect`, `codeql-detect-support`, `github-release-install`. Do not start an action name with a verb (`detect-*`, `install-*`). Directory-scoped files (`scripts/<domain>/`, `test/bats/<path>`) already state the domain by their path, so a verb-first file name is fine there. An event caller is `on-<reusable name>` (`on-ci-markdown` calls `ci-markdown`). The name never carries the trigger: triggers change, and the `on:` block and the `Runs on:` header state them. The `on-loop-<loop name>` callers are the one exception: they all call the shared `ci-loop-caller`, so the name carries the loop, not the reusable. Every reusable `ci-*` / `cd-*` workflow meant for consumers has `example/on-<reusable name>.yaml` (a manual-only deployment is still named for the reusable, not for `workflow_dispatch`; one more example of a reusable that serves several scopes is `example/on-<reusable name>-<scope>.yaml`, such as `on-ci-loop-caller-entity.yaml` for `target_scope: entity`); one that only another reusable calls is exempt and says so in its header. A caller keeps `workflow_dispatch` so it can be run by hand, unless it needs an event payload (`issue_comment`, `workflow_run`, `pull_request_target`, `repository_dispatch`) or writes to branches it did not create (`on-ci-mise-update-lock`, `on-ci-apm-update-lock`). Workflows and the actions they wrap share one stem (`ci-vscode-extensions-update-pins` calls `vscode-extensions-update-pins`). Logic shared by several actions lives under `.github/actions/lib/<domain>/` with one definition per rule (for example `lib/vscode-extensions/`). Map key ordering: ORD-01 in companion `github-actions-workflow` rules.

---

## Failure diagnostics

When a loop step records failure metadata for run logs or action outputs:

1. **MUST** redact sensitive text before persistence (shared `lib/loop/redact.sh` — do not duplicate patterns).
2. **MUST** record via shared `lib/loop/failure_record.sh` (`failure_record_write`).
3. **MUST** export to `GITHUB_OUTPUT` via shared `lib/loop/export_failure_diag.sh` — do not add per-action export duplicates.
4. **MUST NOT** write raw `git push`, `gh`, or CLI stderr to committed logs without redaction.
5. **MUST** pass agent-written text through `redact_sensitive_text` before it is posted to an Issue or PR (comment, review body, inline comment, `fallback_body`, Issue title and body). `deliver_message.sh` and `deliver_issue_create.sh` do; a new delivery path does the same.

---

## Anti-patterns

| Anti-pattern                                                      | Why                                                      |
| ----------------------------------------------------------------- | -------------------------------------------------------- |
| `uses: ...@main` or `@v1.x` for config components                 | Unreproducible; policy violation                         |
| `uses: ./.github/actions/...` inside a composite step             | Broken in consumer repos                                 |
| `uses: ./.github/actions/...` in `ci-*` / `cd-*` workflows        | Distribution break — use remote SHA; bump pin on release |
| Nested `uses:` between config composites                          | Transitive pin drift                                     |
| `${GITHUB_WORKSPACE}/.github/actions/.../lib/run.sh` in workflows | Consumers lack that path                                 |
| `${GITHUB_ACTION_PATH}/../../lib/...` from action `run:` steps    | Wrong depth — use `../lib/...` from action root          |
| Shared logic in a composite's `lib/` instead of `actions/lib/`    | Couples actions; blocks reuse                            |
| Consumer-specific paths in reusables/actions                      | Breaks portability                                       |
| Consumer-tuned `inputs.*.default` paths/globs/excludes in `ci-*`  | Couples distribution to one repo layout                  |
| Hardcoded discovery/prune lists in reusable `run:` steps          | Callers cannot override without forking                  |
| `secrets: inherit` on reusable callers                            | Blocks secret name remapping                             |
| Credentials via `with:` on reusable workflows                     | Wrong channel                                            |
| Action → action via `env.*` from prior action `GITHUB_ENV`        | Hidden contract — use `steps.<id>.outputs.*`             |
| Force-push over `to.branch` on `pr_push`                          | Drops commits from earlier serialized runs               |
| `cancel-in-progress: true` on pr-revise concurrency               | Kills in-flight work; use queue + merge landing          |
| Assigning a global inside a function called via `$(...)`          | The subshell drops the assignment                        |

---

## pr_push and PR-revise concurrency

Design background: [PR Revise Workflow Design](../../docs/explanation/loop-engineering/workflows/loop-github-pr-revise-workflow-design.md#concurrency-and-pr_push-landing).

| Rule                  | Requirement                                                                                                                                                                                                                                      |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Same-PR serialize     | `on-loop-github-pr-revise.yaml` **MUST** keep `concurrency.group` keyed by PR number with `cancel-in-progress: false` and `queue: max`                                                                                                           |
| No last-run-only      | **MUST NOT** cancel in-flight revise runs or force-push agent tips over `to.branch` to keep only the newest run                                                                                                                                  |
| `pr_push` merge       | `loop-finalize` **MUST** land via merge of the agent branch into the latest `to.branch` (`lib/push_target.sh`); conflicts and non-fast-forward pushes **MUST** fail closed                                                                       |
| Full clone            | Jobs that finalize with `pr_push` **MUST** checkout with `fetch-depth: 0` so merge can reach the latest `origin/to.branch`                                                                                                                       |
| Pin release           | Changing `loop-finalize` `pr_push` behavior reaches `ci-loop-agent.yaml` only through the maintainer's SHA pin bump after release (`on-*` callers use the remote refs too, per Pins); merged action code alone does not change dogfood execution |
| Landing contract      | `push_target.sh` checks out `origin/to.branch` in a separate worktree (`lib/loop/target_tree.sh`), merges `origin/agent` with `--no-ff`, pushes without force, with explicit auth, an agent≠to guard, and fail-closed errors                     |
| `pr_create` untouched | Changes to `pr_push` landing **MUST NOT** alter the `pr_create` create-PR path                                                                                                                                                                   |

## Loop judgements (MUST)

Changing what decides whether a loop run proceeds, is skipped, or how an outcome is counted follows [Loop judgements go through the gate](../actions/CLAUDE.md#loop-judgements-go-through-the-gate-must), which also owns the shared name validators and the state-branch read rule. Job `if` in `on-loop-*.yaml` holds only static, cheap self-retrigger and abuse filters (bot sender, event type, label name, and an author association or mention check that is a strict subset of what the gate refuses); the gate owns every run admission decision, and repository visibility is never a trust signal.

## Loops that read untrusted text (MUST)

Applies to `on-loop-*.yaml` callers whose input includes Issue, PR comment, or CI log text (`github-issue-autofix`, `github-pr-revise`, `ci-sweeper`). Rule: [Design Invariant 13](../../docs/explanation/loop-engineering/loop-engineering-design.md#design-invariants).

- `agent_tool_allowlist` holds no repository script or test (`Bash(bash .claude/skills/*/scripts/validate.sh:*)` and the like).
- `agent_maker_instructions` says validation is not run locally and CI validates the PR. `agent_checker_instructions` must not require validation commands or a pass claim: a criterion the maker cannot meet makes every run REJECT.
- Write a permission path rule as `Edit(path)`; `Write(path)` matches no call.
- Bats `loop-caller-parity` pins the first bullet (no `validate.sh` allow rule) and the maker sentence; the checker and `Edit(path)` bullets are not pinned, so check them by hand.

## Cross-job values, landing commits, and trusted ref (MUST)

- A value that two jobs must agree on (artifact name, target key) is computed once and passed as a job output (`needs.<job>.outputs.*`). Do not recompute it in the second job: `GITHUB_RUN_ATTEMPT` changes when only failed jobs are re-run.
- A commit that lands on a PR head (`pr_push` merge commit) **MUST NOT** carry `[skip ci]`. Only state, ledger, and run-log commits on `state_branch` do.
- A step that is not critical (for example Enable Auto-Merge) and runs before `Write State` **MUST** handle its own failure (warn and continue). A failure there would skip `Write State` and lose the pending PR cursor.
- A job that holds a write token (`detect`, `record-skip`, `finalize-l1`, `finalize-l2`) **MUST** check out `inputs.state_branch` on `pull_request*` events (`ref: ${{ startsWith(github.event_name, 'pull_request') && inputs.state_branch || '' }}`), so PR-controlled code never runs with that token. The read-only agent jobs keep the event ref. `test/bats/github-actions/loop-caller-parity.bats` pins the list.
- Shared name validators and where state data is read from: see [Loop judgements go through the gate](../actions/CLAUDE.md#loop-judgements-go-through-the-gate-must). Do not restate them here.

## Verification

Paired Bats when behavior changes (TEST-00): workflow files under `test/bats/github-actions/`, action code under `test/bats/.github/actions/<action>/lib/` and `test/bats/.github/actions/lib/loop/` (mirroring the source path). `pr_push` landing changes **MUST** include `test/bats/.github/actions/loop-finalize/lib/push_target.bats`.

---

## Security

- Reference secrets only via `${{ secrets.NAME }}` or `${{ github.token }}`; never echo tokens.
- Keep `permissions` least-privilege; document `zizmor: ignore[...]` only with justification.
- Do not place real tokens in workflow examples or comments.
- Mask or redact sensitive values in failure messages and logs before persistence.
- Security decisions (boundary violation, unverifiable, accepted risk) follow [Security decisions](../../CLAUDE.md#security-decisions-must) in the root `CLAUDE.md`.
