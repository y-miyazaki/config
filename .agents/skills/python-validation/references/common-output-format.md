# Output Format Specification

Use the following report structure for validation output.

````markdown
# Validation Result: <target>

## Summary

- Status: ✅ PASS | ❌ FAIL
- Tools run: <count>
- Tools passed: <count>
- Tools failed: <count>

## Tool Results

| Tool        | Status                        | Message                                    |
| ----------- | ----------------------------- | ------------------------------------------ |
| <tool-name> | ✅ Pass / ❌ Fail / ⊘ Skipped | OK / <brief error summary> / <skip reason> |

## Error Details

### <Tool Name>

```
<Full command output>
```
````

## Rules

- Run tools in the execution order of `scripts/validate.sh`: ruff check → ruff format → pytest.
- Read each check's status from the script's final block on stderr: one `VALIDATION_RESULT tool=python status=<PASS|FAIL> elapsed=<seconds>s` line, then one `CHECK name=<ruff_check|ruff_format|pytest> status=<PASS|FAIL|SKIP>` line per check with an optional `detail`. Map PASS → `✅ Pass`, FAIL → `❌ Fail`, SKIP → `⊘ Skipped` (the `detail` is the reason).
- The script continues after a failing step (no fail-fast). Report every step that ran, then set the overall status from all of them.
- Report a `SKIP` check as `⊘ Skipped` with its `detail` as the reason (`--skip-tests`, `no test paths`, `no tests collected`). With `--changed-only` and no changed Python files the script prints only `changed_only=SKIP` and no tool lines: report every tool as `⊘ Skipped` (no changed Python files) and Status ✅ PASS.
- If a required tool is missing, the script stops before any check: set Status ❌ FAIL and name the missing tool in `## Error Details`.
- In `## Tool Results`, list every tool in execution order, including skipped ones.
- In `## Error Details`, include only failed tools with their full output.
- If all tools pass: write "All validations passed." in Summary; omit `## Error Details`.
- Status is ❌ FAIL if any tool exits with a non-zero exit code (other than pytest's "no tests collected") or the script stops early; ✅ PASS otherwise.

## Status Symbols

| Symbol | Meaning | When to Use                     |
| ------ | ------- | ------------------------------- |
| ✅     | Pass    | Tool exited 0 (no issues found) |
| ❌     | Fail    | Tool exited non-zero            |
| ⊘      | Skipped | Tool did not run; state reason  |
