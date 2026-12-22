# Python Validation Checklist

## Execution Order

`scripts/validate.sh` runs these steps in this order and continues after a failing step (no fail-fast); the exit code is non-zero when any step failed:

1. `ruff check` — lint with the project's ruff config (`--fix` applies safe auto-fixes)
2. `ruff format --check` — formatting check (`--fix` runs `ruff format` and rewrites files)
3. `pytest` — tests with the project's pytest config (skipped with `--skip-tests`; skipped when path arguments include no directory or test file; exit code 5, no tests collected, is reported as skipped)

`ruff` is always required, and `pytest` unless `--skip-tests` is given; the script stops before any check when a required tool is missing.

## ruff check (LINT)

- LINT-01 (SHOULD): All rules enabled in the project's ruff config pass with zero findings
- LINT-02 (SHOULD): Suppressions (`# noqa`, `ignore`, `per-file-ignores`) name the rule and state why

## ruff format (FMT)

- FMT-01 (SHOULD): Every checked file is already formatted (`ruff format --check` exits 0)

## pytest (TEST)

- TEST-01 (SHOULD): All collected tests pass (exit code 0)
- TEST-02 (SHOULD): Collection succeeds without import errors

## Pass Criteria

- Every step that ran exits with code 0
- Skipped steps are reported as `⊘ Skipped` with the reason
- See [common-output-format.md](common-output-format.md) for output structure
