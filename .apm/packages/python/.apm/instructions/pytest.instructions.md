---
applyTo: "**/test_*.py,**/*_test.py,**/conftest.py"
description: "pytest test authoring conventions for test layout, fixtures, and isolation"
---

# pytest Instructions

## Scope

- Scope covers authoring and updating pytest test modules and `conftest.py` fixtures.
- Production Python rules remain in companion Python rules (stem `python`); this file is the test companion.
- When adding or changing behavior in a Python module, add or update its pytest tests in the same change (MUST) — same obligation as companion Python rules (stem `python`).
- A test must give the same result on a developer machine and on a minimal CI runner (MUST): no result may depend on locally installed tools, the network, or the order tests run in.

## Standards

### Naming Conventions

| Component     | Rule                                                      | Example                                          |
| ------------- | --------------------------------------------------------- | ------------------------------------------------ |
| Test module   | `test_<module>.py`, mirroring the module path under tests | `src/pkg/parser.py` → `tests/pkg/test_parser.py` |
| Test function | `test_<behavior>` in snake_case, one behavior per test    | `test_parse_rejects_empty_input`                 |
| Fixture       | Noun for what it provides                                 | `config_file`, `fake_client`                     |

### Project Configuration

Follow the [pytest good practices](https://docs.pytest.org/en/stable/explanation/goodpractices.html) layout: tests live outside the application code.

| Setting      | Value                                                                    | Why                                                                                      |
| ------------ | ------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------- |
| `addopts`    | `--import-mode=importlib`                                                | Recommended for new projects; test modules do not need unique basenames or `__init__.py` |
| `pythonpath` | Directories that hold shared test helpers or an uninstalled `src` layout | Imports resolve without editing `sys.path` in tests                                      |
| `testpaths`  | The test root                                                            | A bare `pytest` collects only the suite                                                  |

Keep these in the project's pytest config (`pytest.ini`, `pyproject.toml`, or `tox.ini`), not in individual test modules.

### Test Types

| Target                    | Approach                                                                                                                                             |
| ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| Function or class         | Import it and call it directly                                                                                                                       |
| Command-line script       | Run it with `subprocess.run([sys.executable, script, ...], capture_output=True, text=True, check=False)`; assert on `returncode`, stdout, and stderr |
| External command it calls | Stub executable under `tmp_path` prepended to `PATH` through `monkeypatch.setenv`, or `pytest.skip` with a reason when the real tool is required     |

## Guidelines

### Layout (LAYOUT)

- LAYOUT-01 (SHOULD): Keep tests in a test tree outside the application package, mirroring the source path
- LAYOUT-02 (SHOULD): Put fixtures used by several modules in the nearest common `conftest.py`; keep single-use setup in the test module

### Fixtures and Isolation (ISO)

- ISO-01 (MUST): Write files only under `tmp_path` (or `tmp_path_factory`); never in the working tree or at a fixed `/tmp` path
- ISO-02 (MUST): Change environment variables, the working directory, and module attributes only through `monkeypatch`
- ISO-03 (MUST): Never call real network services or cloud APIs; replace them with fakes or stubs
- ISO-04 (SHOULD): Use function-scoped fixtures for mutable state; widen the scope only for read-only, expensive setup

### Assertions (ASSERT)

- ASSERT-01 (SHOULD): Use plain `assert` on exact values; use `pytest.approx` for floats
- ASSERT-02 (MUST): Assert exceptions with `pytest.raises(SpecificError, match=...)`, not a bare `Exception`
- ASSERT-03 (SHOULD): Assert on the observable result (return value, file content, output), not only on mock calls

### Parametrize (PARAM)

- PARAM-01 (SHOULD): Use `@pytest.mark.parametrize` for cases that differ only by inputs and expected values; never loop over cases inside one test
- PARAM-02 (SHOULD): Give opaque parameter values readable `ids`

### Test Anti-Patterns (TAP)

- TAP-01 (MUST): A test that passes only because a tool, version, or service is installed locally — stub it or skip with a reason
- TAP-02 (SHOULD): `skip` or `xfail` without a `reason`, or `xfail` without `strict=True` when the failure is known
- TAP-03 (SHOULD): Editing `sys.path` inside test modules instead of the pytest `pythonpath` setting
- TAP-04 (SHOULD): Changing production code only to make it patchable when a parameter or fixture would do

### Code Modification Guidelines

- Open the nearest sibling test module and its `conftest.py` and mirror their layout and helpers before writing new tests.

## Testing and Validation

Operational notes:

- Run one module with `pytest <path>/test_<module>.py`; the project config supplies the remaining options.

On-demand validation: see python-validation skill SKILL.md.
