# CLAUDE.md

Behavioral rules for `test/pytest/**`. Python scripts are tested with pytest; shell scripts stay with Bats ([test/bats/CLAUDE.md](../bats/CLAUDE.md)). Settings: [pytest.ini](../../pytest.ini).

---

## Layout and headers (MUST)

| Rule           | Requirement                                                                                                                                                                                      |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Suite path     | Mirror the source path: `scripts/lib/x.py` -> `test/pytest/scripts/lib/test_x.py`; `.apm/packages/<pkg>/.apm/skills/<skill>/scripts/x.py` -> `test/pytest/.apm/packages/<pkg>/<skill>/test_x.py` |
| Header         | Module docstring starts with `Tests for <repo-relative path>`, then one bullet per guaranteed behavior                                                                                           |
| Shared helpers | `from helpers import ROOT, load_module, run_script` (`test/pytest/helpers.py`); fixtures in `conftest.py`. Do not copy the helpers into a suite                                                  |
| Test names     | `test_<behavior>` in snake_case, one behavior per test; table-like cases use `pytest.mark.parametrize`                                                                                           |

## Isolation (MUST)

- Write only under `tmp_path`; never create files in the repository working directory or at a fixed path under `/tmp`.
- Never call real AWS, GitHub or the network; mock with `monkeypatch` or a stub executable on `PATH` under `tmp_path`.
- Do not depend on tools installed only on a developer machine: stub them or `pytest.skip` with a reason.
- Test a script's CLI through `run_script` (subprocess), its functions through `load_module`.

## Running

- `pytest` runs the whole suite (hook-covered at `Stop` by `python-hooks-*`); run one file with `pytest test/pytest/<path>/test_x.py`.
- Lint and format come from the `ruff` hooks; `ruff.toml` allows `assert` under `test/pytest/**`.
