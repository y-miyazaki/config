# Python Validation Troubleshooting

## Missing Tools

| Symptom                          | Action                                                                                                          |
| -------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| `Missing required tools: ruff`   | Install ruff with the project's toolchain manager; report the missing tool and stop                             |
| `Missing required tools: pytest` | Install pytest in the environment that runs the tests, or rerun with `--skip-tests` when tests are out of scope |

## ruff check Failures

1. Read the rule code in each finding (for example `F401`, `B006`) and the rule's page in the [ruff rules reference](https://docs.astral.sh/ruff/rules/).
2. Fix the code. For findings marked fixable, rerun with `--fix` and review the diff.
3. Suppress a finding only when the rule does not fit the code: use `# noqa: <code>` on the line with a reason, never a bare `# noqa`.

## ruff format Failures

- `Would reformat: <file>` means the file differs from the formatter output. Rerun with `--fix`, review the diff, and rerun without `--fix` to confirm.
- When `ruff check` and `ruff format` keep undoing each other, the ruff config enables a rule that conflicts with the formatter; see [conflicting lint rules](https://docs.astral.sh/ruff/formatter/#conflicting-lint-rules).

## pytest Failures

| Symptom                                             | Likely cause and action                                                                                                                                                                   |
| --------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ImportError` / `ModuleNotFoundError` at collection | The import path is not configured: set `pythonpath` or install the package in the test environment ([pytest import modes](https://docs.pytest.org/en/stable/explanation/pythonpath.html)) |
| `import file mismatch`                              | Two test modules share a basename under the default import mode; use `--import-mode=importlib` or rename one                                                                              |
| Passes locally, fails in CI                         | The test depends on a locally installed tool, the network, or test order; stub the dependency or skip with a reason                                                                       |
| `no tests collected` (reported as skipped)          | The path holds no tests matching the configured `python_files` pattern; pass the test directory instead                                                                                   |

Rerun a single failing test with `pytest <path>::<test_name>` while fixing it, then rerun `scripts/validate.sh`.
