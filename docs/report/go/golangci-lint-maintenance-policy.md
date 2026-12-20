# Golangci-lint Maintenance Workflow

This document defines a future-facing workflow for maintaining `.golangci.yaml`.
It is a policy for how to update, review, and validate linter configuration, not a changelog of past edits.

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | Added the official changelog as an authoritative reference and a changelog review step (Stage 1). Added clean-up rules for `_vN` replacement linters, deprecated settings keys, and renamed sub-analyzers (Stage 3), based on golangci-lint v2.12.0-v2.16.0 changelog entries (gomodguard_v2, exhaustruct_v5, exhaustive option renames, govet modernize renames). Verified the CLI reference lists `config verify`. Unverified: whether `help linters --json` remains supported (the CLI reference documents `--json` only on `golangci-lint linters`; the configuration file docs still use `help linters --json`) |
| 2026-05-24 | 初版作成 (date taken from the git history of this file)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |

## Scope

- Target file: `.golangci.yaml`
- Authoritative references:
  - https://golangci-lint.run/docs/configuration/file/
  - https://golangci-lint.run/docs/linters/configuration/
  - https://golangci-lint.run/docs/product/changelog/

## Principles

- Keep changes minimal and reviewable.
- Apply explicit markers only to changed lines:
  - `(Deprecated)`
- Keep `linters.settings` entries in A-Z order under the root.
- Do not keep stale configuration:
  - If a linter is not present in current official docs, remove it from both `linters.enable` and `linters.settings`.

## Workflow

1. Discover current linter set.
2. Classify each target linter as one of: `enable`, `comment out`, `remove`, `deprecated`.
3. Apply `linters.enable` updates with markers on changed lines only.
4. Apply `linters.settings` updates in A-Z order.
5. Remove unsupported linters line-by-line from both sections.
6. Run verification gates before finalizing.

### Stage 1: Discover

- Pull the local authoritative list from the installed binary.
- Confirm deprecated status from the same source.
- Read the official changelog for every version between the old and the new one. Minor releases also rename settings keys and sub-analyzers without adding or removing a linter, and the linter list does not show those changes.

### Stage 2: Edit

- Update `linters.enable` first, then `linters.settings`.
- For linters with no configurable settings in official docs:
  - Do not add schema-breaking YAML keys.
  - Add a commented placeholder in `linters.settings` if traceability is needed.

### Stage 3: Clean Up

- Remove unknown or obsolete linters from:
  - `linters.enable`
  - `linters.settings`
- Mark deprecated linters in `linters.enable` with `(Deprecated)`.
- When a linter is replaced by a versioned successor (for example `exhaustruct` -> `exhaustruct_v5` in v2.13.0, `wsl` -> `wsl_v5` in v2.2.0), move its settings to the successor's new configuration format instead of copying keys as-is.
- Replace deprecated settings keys even when they still partially work (for example the `exhaustive` key renames in v2.15.0).
- Update renamed or removed sub-analyzer names, including commented-out entries kept for traceability (for example govet `modernize` in v2.13.0: `fmtappendf` removed, `waitgroup` renamed to `waitgroupgo`).

## Decision Rules

- Enable a linter only when it provides clear net value and acceptable noise.
- Keep candidates commented out when impact is uncertain.
- Prefer maintained replacements for deprecated linters.
- Avoid introducing rule sets that require broad immediate refactors unless explicitly planned.

## Verification Gate

Run all commands below after each maintenance change.

```bash
golangci-lint help linters --json > tmp/golangci-linters.json
golangci-lint config verify --config .golangci.yaml
git diff --check -- .golangci.yaml
```

Optional inspection:

```bash
jq -r '.[].name' tmp/golangci-linters.json | sort
```

Completion criteria:

- `golangci-lint config verify` passes.
- No `git diff --check` errors.
- Markers are applied only to changed lines.
- `linters.settings` ordering is preserved.

## Operational Notes

- Re-run this workflow whenever golangci-lint version changes.
- Treat this file as policy; project-specific enable/disable decisions belong in PR descriptions or issue discussions.
- Reviewer/instructions boundary rule is defined in [linter-review-boundary.md](../governance/linter-review-boundary.md).
