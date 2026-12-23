---
name: python-validation
description: >-
  Validate Python linting, formatting, and tests with ruff and pytest for maintainable code delivery.
  Use when committing Python changes, running CI validation, or debugging failing ruff or pytest checks.
argument-hint: "[paths or globs] [--fix] [--changed-only] [--skip-tests] [--quiet|--verbose]"
license: Apache-2.0
metadata:
  author: y-miyazaki
  version: "1.0.0"
---

## Input

| Argument         | Required | Values                                                                                                                                      | Default                                |
| ---------------- | -------- | ------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| `paths or globs` | No       | Directories, `.py`, or `.pyi` files; repeatable; the shell expands globs                                                                    | The caller's current working directory |
| `--fix`          | No       | Flag                                                                                                                                        | Off (read-only)                        |
| `--changed-only` | No       | Flag                                                                                                                                        | Off                                    |
| `--skip-tests`   | No       | Flag                                                                                                                                        | Off                                    |
| `--quiet`        | No       | Flag. Suppress non-error output; errors and the final `VALIDATION_RESULT` block (stderr) are still printed; not combinable with `--verbose` | Off                                    |
| `--verbose`      | No       | Flag                                                                                                                                        | Off                                    |

- Paths: ruff checks every path; pytest receives only the paths that are directories or test files (`test_*.py`, `*_test.py`) and is skipped when none remain; a path that does not exist, or a file that is not `.py`/`.pyi`, is an error. With no path, pytest runs the suite the project's pytest config defines. Pass an explicit path when the working directory is not the project
- Validation script (required): `<skill-dir>/scripts/validate.sh`, run with the repository root as the working directory (the working directory decides the default target and which ruff and pytest config applies)
- `--fix`: applies `ruff check --fix` and `ruff format` in place
- `--changed-only`: ruff checks only `.py`/`.pyi` files with uncommitted git changes (staged, unstaged, untracked); path arguments narrow the set; pytest runs as without the flag; exits 0 with nothing checked when none changed
- `--skip-tests`: skip pytest (pytest need not be installed)
- `--quiet`: suppress section banners and INFO logs; errors and the final `VALIDATION_RESULT` block (stderr) are still printed
- `--verbose`: INFO logs (targets and modes)

## Output Specification

Return structured Markdown in accordance with [references/common-output-format.md](references/common-output-format.md). That file is the source of truth for the output contract.

Structured validation results in fixed tool order.

## Execution Scope

- **Always use `scripts/validate.sh`** for validation. Run a single tool directly only to debug one failure (see [references/common-troubleshooting.md](references/common-troubleshooting.md)).
- The script runs every step even after a failure (no fail-fast); see [references/common-checklist.md](references/common-checklist.md) for order and skip conditions.
- The project's ruff and pytest configuration decide rules and test selection; do not pass extra rule selections.
- **Limit:** a path argument counts as a test file only when it is named `test_*.py` or `*_test.py`, even if the project's `python_files` setting names tests differently; such a path is not passed to pytest, so run pytest directly for it.
- **Do not modify source files** except through `--fix`.
- **Do not create or delete files**.

### USE FOR:

- run deterministic Python lint, format, and test validation before commit or merge
- reproduce CI failures for ruff or pytest checks
- apply ruff auto-fixes and formatting with `--fix`

### DO NOT USE FOR:

- perform architecture, design, or test-quality reviews
- generate new source code or tests as a primary task
- validate non-Python projects

## Reference Files Guide

- [common-checklist.md](references/common-checklist.md) (always read)
- [common-output-format.md](references/common-output-format.md) (always read)
- [common-troubleshooting.md](references/common-troubleshooting.md) (read on failure)

## Workflow

1. From the repository root, run `bash <skill-dir>/scripts/validate.sh`.
2. For fast iteration, run `bash <skill-dir>/scripts/validate.sh <path>` where `<path>` is a directory or Python file (several paths are allowed).
3. Use `--fix` only for ruff auto-fixes and formatting, then review the diff.
4. Retry at most 2 times after fixes; if checks still fail, return blocking failures and stop.

### Error Handling

| Condition                             | Severity    | Action                                                                                      |
| ------------------------------------- | ----------- | ------------------------------------------------------------------------------------------- |
| `scripts/validate.sh` missing         | Fatal       | Stop; report missing script                                                                 |
| `ruff` or `pytest` missing            | Fatal       | Script stops before any check; report the missing tool; set `Status: ❌ FAIL`               |
| Path missing or not a Python file     | Fatal       | Script exits non-zero before any check; report the rejected path                            |
| pytest collects no tests              | Info        | Script reports pytest as `SKIP` (`no tests collected`); report `⊘ Skipped` with that reason |
| Single tool fails, others succeed     | Recoverable | Report every tool; mark the failed tool ❌ Fail with exit status                            |
| All tools fail                        | Fatal       | Set `Status: ❌ FAIL` with per-tool output summaries in `## Error Details`                  |
| `common-checklist.md` unavailable     | Fatal       | Stop; report missing dependency                                                             |
| `common-output-format.md` unavailable | Recoverable | Note missing file; emit `## Summary`, `## Tool Results`, and `## Error Details` only        |

### Examples

- Prompt: `Validate Python lint, formatting, and tests`
- Command (from the repository root): `bash <skill-dir>/scripts/validate.sh`
- Result: Structured report per [references/common-output-format.md](references/common-output-format.md) (per-tool pass/fail).
