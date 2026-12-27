@AGENTS.md

# Project Instructions

## Edit routing (MUST)

| Edit here (source of truth)                                                                                                                                                                           | Sync targets (commit; do not hand-edit)                                                                                                                                  |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `.apm/packages/<pkg>/` (instructions, skills, hooks, MCP config)                                                                                                                                      | `.agents/`, `.claude/`, `.codex/`, `.cursor/`, `.kiro/`, `.vscode/`, `apm_modules/` — materialized by `apm install`; commit after sync, edit only under `.apm/packages/` |
| `scripts/lib/`                                                                                                                                                                                        | `.apm/packages/*/.apm/skills/*/scripts/lib/`                                                                                                                             |
| `scripts/{shell-script,go,python,terraform}/validate.sh`, `scripts/shell-script/fix_function_doc_order.sh`, `scripts/terraform/check_attr_order.py`                                                   | Paired skill `scripts/` copy                                                                                                                                             |
| `.apm/packages/<pkg>/.apm/skills/<skill>-review/references/category-*.md`                                                                                                                             | Generated `## Guidelines` in instructions (unless accepting overwrite on next sync)                                                                                      |
| Repo-only paths (for example `cmd/terraform/` (source of the committed `scripts/terraform/module_updater` binary — rebuild with `make build` there), `.github/actions/**/lib/`, `.github/workflows/`) | —                                                                                                                                                                        |

**Distributable vs maintainer-only:** `.apm/packages/**` ships to other repositories — portable wording only. This-repo rules → [.apm/CLAUDE.md](.apm/CLAUDE.md) or this file, never package sources.

**Docs sync (MUST):** code and docs move together (see Documentation Sync in `AGENTS.md`). Search for the docs first; for `.github/workflows/**` and `.github/actions/**` the code-to-docs map is in [.github/workflows/CLAUDE.md](.github/workflows/CLAUDE.md#docs-sync-must).

## Permission parity (MUST)

These three files express one permission policy for different agents. They are repo-owned and hand-edited: `apm install` does not materialize them, so the `.cursor/` sync-target row above does not apply to `cli.json` or `permissions.json`.

Restrictions and hooks that apply only to this repository (for example denying edits to the sync targets, or the `scripts/self/hooks/bats_changed.sh` Stop hook) belong in the git-ignored `.claude/settings.local.json`, not in these shared files: this project is meant to be reusable, so shared settings stay generic. Their absence from the shared files is intentional.

| File                       | Permission surface                                                                                             |
| -------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `.claude/settings.json`    | `permissions.allow` / `deny` / `ask` — `Bash(cmd:*)`, `Read(glob)`, `WebFetch`, `mcp__<server>`                |
| `.cursor/cli.json`         | `permissions.allow` / `deny` — `Shell(cmd)`, `Read(glob)`, `WebFetch(domain)`, `Mcp(server:tool)`              |
| `.cursor/permissions.json` | `terminalAllowlist` (bare command), `mcpAllowlist`; no deny array — denials go in `autoRun.block_instructions` |

Change one, change all three in the same commit, at the same permission level. A command added to one allowlist is added to every allowlist; a command denied in one is denied — not merely dropped from allow — in every file that has a deny mechanism, and recorded as a `block_instructions` sentence in `.cursor/permissions.json`. A command that exists in only one agent's toolchain still gets an entry everywhere it is expressible. Translate syntax per the table rather than copying a rule verbatim between files, and keep each list in its existing sort order.

## Hook-covered tools (MUST)

Do not run a tool directly when a hook in `.claude/settings.json` already runs it (`Stop` / `PostToolUse`); the hook result is the source of truth. Check `hooks` in `.claude/settings.json` first. If the hooks cannot be read, treat the tools below as hook-covered.

| Hook-covered tool     | Trigger                     |
| --------------------- | --------------------------- |
| `actionlint`          | `Stop`                      |
| `ghalint`             | `Stop`                      |
| `betterleaks`         | `Stop`                      |
| `go test`             | `Stop`                      |
| `golangci-lint`       | `Stop`                      |
| `markdown-link-check` | `Stop`                      |
| `markdownlint-cli2`   | `Stop`                      |
| `prettier`            | `PostToolUse` (Edit, Write) |
| `pytest`              | `Stop`                      |
| `ruff check`          | `Stop`                      |
| `ruff format`         | `PostToolUse` (Edit, Write) |
| `shellcheck`          | `Stop`                      |
| `shfmt`               | `PostToolUse` (Edit, Write) |
| `zizmor`              | `Stop`                      |

Code review is requested by the review-gate `Stop` hook (not a tool to skip): it asks for a review whenever the working-tree diff differs from the one it already reported or saw reviewed in the session (the diff hash), so a change you made after a review is asked about again. Run `/code-review` on the whole diff (no path argument: a review limited to a target is not recorded) before handing back (the hook then stays silent), handle the findings per Review Limits in `AGENTS.md` (they also apply when the hook asks again), and report the review and its dispositions in Completion. Choose the review depth by change size and risk (light for a small follow-up to a diff already reviewed in the session, deeper for new logic or risky changes), and prefer a reviewer on a different model than the session's unless the hook names one.

`shfmt`, `ruff format` and `prettier` run after both the Edit and Write tools. The `Stop` hook also runs `scripts/self/apm/sync_apm_artifacts.sh` (sync, not a lint tool). The sync is hook-covered too: do not run `apm install`/sync by hand. Its output and the sync targets stay out of Completion (`AGENTS.md` Completion: automatic processes).

## AGENTS.md portability (MUST)

`AGENTS.md` is a generic agent constitution meant to be reused across repositories. Do not write repo-specific names in it (paths, skill names, tool names, hook lists, sync targets); put those in this file or the nearest `CLAUDE.md`.

## Security decisions (MUST)

Applies to every file in this repository (workflows, actions, scripts, Dockerfiles, lint configs). Put every decision that affects security into exactly one class and apply that class's response. Do not decide case by case: the response follows from the class.

| Class              | Applies when                                                                                                                                       | Response                                                                                                                                                             |
| ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Boundary violation | An agent or untrusted input crosses a boundary: a denylisted path, a tampered tree, an unsafe path name, untrusted text reaching an execution path | Stop the run at once. No retry (a retry starts on top of the violating tree), nothing reaches a remote, the reason is recorded (Design Invariant 8)                  |
| Unverifiable       | A fact, checksum, signature, token or value cannot be read or checked, or its value is unknown                                                     | Fail closed: refuse or skip with a reason. Never fall back silently to a weaker path; an exception is written in the design doc and in the action or workflow header |
| Accepted risk      | The risk cannot be fixed here, or fixing it costs more than the risk                                                                               | Keep it and write `NOTE: accepted: <risk>. Why: <reason>. Revisit: <condition>` under Design Rules in the file header. A risk that is not written down is a defect   |

- An ordinary quality or scope failure (checker REJECT, allowlist miss) is not a security decision and keeps its retry.
- A new check names its class in the change. A class is never weakened (boundary violation to retry, fail closed to fallback) without changing this table and [Design Invariant 12](docs/explanation/loop-engineering/loop-engineering-design.md#design-invariants) in the same change.
- Every new boundary check adds a Bats case proving the run stops; every new fail-closed check adds one proving it refuses.

## Conventions

| Topic           | Rule                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Skill defects   | When running a skill exposes a problem in the skill itself (wrong step, missing rule, misleading doc, broken script), fix the skill in the same session: edit its source under `.apm/packages/<pkg>/` (never the sync targets), keep the fix minimal, never overwrite or revert changes you did not make, and report the fix in Completion. This is the user's standing approval for the skill edit only; it does not extend to other off-scope changes. Skills with no source under `.apm/packages/` are reported, not edited. |
| Temporary files | Disposable intermediates (scratch output, probe scripts, downloads, `mktemp` files, test fixtures) go to the system temp dir (`/tmp`, `mktemp`, `BATS_TEST_TMPDIR`) so they disappear on their own. Write to the git-ignored `tmp/` only what must outlive the session and be read again (progress notes, reports handed to the user).                                                                                                                                                                                          |
