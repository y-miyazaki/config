# CLAUDE.md

Behavioral rules for `test/bats/**`. Generic Bats rules live in the companion Bats rules (`.claude/rules/bats.md`); this file holds only what is specific to this repository. Script rules: [scripts/CLAUDE.md](../../scripts/CLAUDE.md).

---

## Layout and headers (MUST)

| Rule            | Requirement                                                                                                                                                                                                                                                                  |
| --------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Suite path      | Mirror the source path: `scripts/lib/aws.sh` -> `test/bats/scripts/lib/aws.bats`; `.github/actions/<action>/lib/x.sh` -> `test/bats/.github/actions/<action>/lib/x.bats` (`lib/internal/x.sh` -> `lib/internal/x.bats`); workflow suites live in `test/bats/github-actions/` |
| Header          | `# Tests for <repo-relative path>` exactly, then `# Use cases:` with one bullet per guaranteed behavior. `scripts/self/hooks/bats_changed.sh` maps a changed script to its suites through this line                                                                          |
| Shared helpers  | Load `support/common.bash` with the walk-up loader; use `support/` helpers (`aws_mock.bash`, `gh_mock.bash`, `git_test_mock.bash`, `shell_tool_mock.bash`, `action_yml.bash`) instead of copying mocks                                                                       |
| Repository root | Use `bats_workspace_root` / `bats_source_rel`; suites assume the working directory is the repository root                                                                                                                                                                    |

**When a suite does not mirror one source file:** a suite that pins one behavior across several scripts (`scripts/cli_usage_exit_codes.bats`, `validate_option_aliases.bats`, `db_schemaspy_cache_dir.bats`) sits directly under `test/bats/scripts/`, is named for the concern (not for one script), and lists every script it covers in its `# Tests for` line. A suite for one function of a file that has its own suite (`lib/aws_paginate_items.bats`) is named `<file>_<function>.bats` next to the main suite. Everything else mirrors the source path.

## Tests must not depend on the machine (MUST)

CI installs only what the `Setup *` and `Install *` steps of `.github/workflows/ci-shell-script.yaml` list (at the time of writing Bats, GNU parallel, `shfmt` and ShellSpec), on top of the runner's system tools; that workflow is the source of truth, so update this paragraph when the steps change. A developer machine also has the `mise` tools (`golangci-lint`, `terraform`, `tflint`, `trivy`, ...), so a test can pass locally and fail in CI.

- Do not rely on a tool outside the CI set. Mock it (shim under `BATS_TEST_TMPDIR`, prepended to `PATH`) or `skip` with a reason when the real tool is required.
- Fix a machine-dependent test in the test, never by changing the script's behavior: scripts require their tools first ([scripts/CLAUDE.md](../../scripts/CLAUDE.md)), so give the test mocks (`mock_tool_write`) for every tool the script requires.
- To prove a no-tool path, run with a system-only `PATH` (`env PATH=/usr/bin:/bin ...`) after checking `command -v <tool>` fails there; do not filter one directory out of `PATH` (here the `mise` shims directory holds every tool, so the filter removes nothing useful).
- Never call real AWS, GitHub or the network. Use `aws_mock.bash` / `gh_mock.bash` and local bare git repositories.
- A new test for a bug must fail on the old code: revert the fix temporarily (or run the test on `git show HEAD:<file>`) and confirm it fails before keeping it.
- A green local run is not proof for CI. When a CI-only failure appears, reproduce the CI environment (tool set, `PATH`, working directory) instead of re-running the same command.

## Isolation (MUST)

CI runs `bats --jobs "$(nproc)" --no-parallelize-within-files`: suites run in parallel, so files must not share state.

- Write only under `BATS_TEST_TMPDIR`; never create files in the repository working directory or at a fixed path under `/tmp`. Create fixtures in `setup()`, remove them in `teardown()` when they live outside `BATS_TEST_TMPDIR`.
- A test that changes the working directory does it inside `run bash -c 'cd ... && ...'`, never as a bare `cd` before `run`.
- Isolate git: create repositories with `bats_git_fresh_repo` (local identity); do not read or write the repository's own `.git`, and do not rely on the caller's `GIT_*` variables or global config.
- A script whose `main` runs when sourced (no entry guard) cannot be unit-tested function by function; test it through `run bash <script>`, or add the guard in the same change.

## Running (SHOULD)

- Run the suites for the files you changed (`bats test/bats/<path>.bats`). The full suite (`bats -r test/bats`) takes about four minutes; run it before opening a PR, not after every edit.
- The Stop hook `scripts/self/hooks/bats_changed.sh` runs the suites mapped from changed files (through the `# Tests for` header, including a glob header such as `common-hooks-*` for a changed package hook script) plus, for a changed `scripts/lib/*.sh`, the suites that mention `lib/<name>.sh`. A suite that fails or is cut off by the timeout stays in `.claude/tmp/bats-pending` and runs again on the next stop until it passes. Suites that reach a library only indirectly (through `all.sh`) are still not mapped: run those yourself when you change `scripts/lib/`.
- The Stop hook `scripts/self/hooks/bats_pairing.sh` blocks when a changed `*.sh`/`*.bash` has no changed suite (no `# Tests for` header match, or the mapped suite is unchanged); it reports once per set of unpaired files.
- The distributed Stop hook `review_gate.sh` (`.apm/packages/common-hooks-*`) asks for a `/code-review` when the working-tree diff hash differs from the one already reported in the session; `REVIEW_GATE_DISABLED=1` turns it off.
