---
applyTo: "**/*.py"
description: "Python Development Instructions"
---

# Python Development Instructions

## Scope

- Scope covers implementing, testing, and validating Python source code.
- When adding or changing behavior, add or update pytest tests in the same change (MUST).
- Test authoring conventions live in companion pytest rules (stem `pytest`).
- Never swallow exceptions silently: no bare `except:` and no `except Exception: pass` without logging or re-raising (ERR-01).
- Run external commands with an argument list, never `shell=True` with interpolated input (SEC-01).

## Standards

### Tool Standards

| Concern | Tool          | Notes                                                                                                |
| ------- | ------------- | ---------------------------------------------------------------------------------------------------- |
| Lint    | `ruff check`  | Rule selection lives in the project's ruff config (`ruff.toml` or `[tool.ruff]` in `pyproject.toml`) |
| Format  | `ruff format` | Owns layout and line length; do not hand-format against it                                           |
| Tests   | `pytest`      | Settings live in the project's pytest config; see companion pytest rules (stem `pytest`)             |

### Ruff Configuration Baseline

Use this baseline when a project has no ruff config yet; extend it rather than replacing it.

| Setting                 | Value                                                                                                     | Why                                                                                                           |
| ----------------------- | --------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| `target-version`        | Oldest Python version the project supports                                                                | Keeps `UP` (pyupgrade) fixes valid for every supported interpreter                                            |
| `lint.select`           | `A`, `B`, `C4`, `E`, `F`, `FURB`, `I`, `N`, `PERF`, `PIE`, `PTH`, `RET`, `RUF`, `S`, `SIM`, `UP`, `W`     | Bugs (F, B), security (S), modernization (UP, PTH, FURB, C4, PIE, PERF), simplification, naming, import order |
| `lint.ignore`           | `E111`, `E114`, `E117`, `W191` (plus any other rule the ruff docs list as conflicting with the formatter) | These rules conflict with `ruff format`                                                                       |
| `lint.per-file-ignores` | `S101` for test files                                                                                     | pytest relies on plain `assert`                                                                               |

Add an `ignore` entry only with a trailing comment that states why the rule does not fit the project.

### Script Entry Points

| Element     | Rule                                                                                                       |
| ----------- | ---------------------------------------------------------------------------------------------------------- |
| Entry guard | `if __name__ == "__main__": sys.exit(main())` — importing the module runs nothing                          |
| `main`      | Accepts `argv: list[str] \| None = None`, parses with `argparse`, returns the exit code instead of exiting |
| Output      | Results to stdout, diagnostics and errors to stderr                                                        |

## Guidelines

### Code Standards (CODE)

- CODE-01 (SHOULD): Annotate public function signatures with type hints
- CODE-02 (SHOULD): Document public modules, classes, and functions with docstrings
- CODE-03 (SHOULD): Keep the public API explicit
- CODE-04 (SHOULD): Use names that state intent and do not shadow built-ins

### Error Handling (ERR)

- ERR-01 (MUST): Never swallow exceptions silently
- ERR-02 (SHOULD): Catch the narrowest exception and keep try blocks small
- ERR-03 (SHOULD): Preserve the cause when translating exceptions
- ERR-04 (SHOULD): Do not leak internals in user-facing error messages
- ERR-05 (SHOULD): Set timeouts and bound retries on external calls

### Function Design (FUNC)

- FUNC-01 (SHOULD): Split functions that mix I/O, parsing, and decision logic
- FUNC-02 (SHOULD): Keep import-time side effects out of modules
- FUNC-03 (SHOULD): Avoid module-level mutable state in library code

### Global / Base (G)

- G-01 (MUST): No secrets or production identifiers in source, logs, or fixtures
- G-02 (MUST): Never use a mutable default argument that the function mutates, stores, or returns
- G-03 (SHOULD): Use timezone-aware datetimes for stored, compared, or transmitted times
- G-04 (SHOULD): Pass an explicit encoding to text-mode file and process I/O
- G-05 (SHOULD): Do not mutate a collection while iterating over it

### Python Design (PY)

- PY-01 (SHOULD): Release resources with context managers
- PY-02 (SHOULD): Use pathlib for path manipulation
- PY-03 (SHOULD): Model structured records with typed classes
- PY-04 (SHOULD): Prefer the standard library over hand-rolled code and new dependencies
- PY-05 (SHOULD): Report diagnostics through logging in library code

### Security (SEC)

- SEC-01 (MUST): Never pass untrusted input to a shell
- SEC-02 (MUST): Never deserialize or evaluate untrusted data with code-executing loaders
- SEC-03 (SHOULD): Confine externally supplied paths to the intended base directory
- SEC-04 (MUST): Create temporary files securely
- SEC-05 (SHOULD): Validate inputs at trust boundaries and parameterize queries
- SEC-06 (SHOULD): Mask secrets in logs, exceptions, and object representations
- SEC-07 (SHOULD): Use the secrets module for tokens and keep TLS verification on

### Code Modification Guidelines

- When adding or changing behavior, add or update pytest tests in the same change; follow companion pytest rules (stem `pytest`) for test layout.

## Testing and Validation

Operational notes:

- Test authoring conventions: companion pytest rules (stem `pytest`).

On-demand validation: see python-validation skill SKILL.md.
