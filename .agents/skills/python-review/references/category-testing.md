# Testing (TEST)

**TEST-00 (MUST): Add or update pytest tests in the same change as behavior**

Check: When adding or materially changing behavior in a module, are corresponding pytest tests added or updated in the same change?
Why: Untested behavior changes are hard to review and regress silently (see [Google eng-practices: Keep related test code in the same CL](https://google.github.io/eng-practices/review/developer/small-cls.html#test_code))
Fix: Add `test_*` functions in the test module that covers the changed module, following the repository's existing test layout; cover the normal path, an error path, and boundaries

**TEST-01 (SHOULD): Parametrize cases that share setup and differ only by inputs**

Check: Are cases that differ only by inputs and expected values written with `@pytest.mark.parametrize` (with readable `ids` when values are opaque), rather than copy-pasted test functions or a loop inside one test?
Why: A loop stops at the first failing case and hides the rest; copy-pasted tests drift apart (see [pytest: Parametrizing tests](https://docs.pytest.org/en/stable/how-to/parametrize.html))
Fix: Move inputs and expected values into `@pytest.mark.parametrize`; add edge cases (empty, boundary, invalid input) as rows

**TEST-02 (MUST): Isolate tests from the host and from each other**

Check: Do tests write only under `tmp_path`, set environment variables, working directory, and attributes through `monkeypatch`, avoid real network calls, and pass in any order?
Why: Tests that touch the repository tree, the home directory, real services, or shared state pass or fail depending on the machine and test order (see [pytest: tmp_path](https://docs.pytest.org/en/stable/how-to/tmp_path.html) and [pytest: monkeypatch](https://docs.pytest.org/en/stable/how-to/monkeypatch.html))
Fix: Use `tmp_path` for files, `monkeypatch.setenv`/`monkeypatch.chdir`/`monkeypatch.setattr` for process state (undone after the test), and fakes for network calls; mark tests that need real services so they can be selected separately

**TEST-03 (SHOULD): Assert specific outcomes**

Check: Do assertions compare exact values or states, and do exception tests use `pytest.raises(SpecificError, match=...)` rather than only checking truthiness, `is not None`, or that no exception was raised?
Why: Weak assertions pass when the result is wrong, so the test does not detect the regression it exists for (see [pytest: Assertions about expected exceptions](https://docs.pytest.org/en/stable/how-to/assert.html#assertions-about-expected-exceptions))
Fix: Assert on the returned value, written file content, or raised exception type and message; use `pytest.approx` for floating-point comparisons

**TEST-04 (SHOULD): Mock only at external boundaries, where the name is looked up**

Check: Do mocks replace external dependencies (network, clock, subprocess, third-party clients) rather than the unit under test or its internal helpers, patch the name where the code under test looks it up, and use `autospec=True` (or `create_autospec`) so call signatures are checked?
Why: Patching the definition site leaves the code under test using the real object; unspecced mocks accept any call, so tests keep passing after the real interface changes (see [unittest.mock: Where to patch](https://docs.python.org/3/library/unittest.mock.html#where-to-patch) and [Autospeccing](https://docs.python.org/3/library/unittest.mock.html#autospeccing))
Fix: Patch `module_under_test.dependency`; enable autospec; assert on the unit's observable result, not only that the mock was called

**TEST-05 (SHOULD): Inject time, randomness, and environment into the code under test**

Check: Does code under test read the clock, random numbers, or environment variables directly in ways that make results vary between runs, instead of accepting them as parameters or fixtures?
Why: Hidden time and randomness make tests flaky and force broad patching
Fix: Pass a clock, `random.Random(seed)` instance, or configuration object as a parameter with a production default; fix the value in tests

**TEST-06 (SHOULD): Share fixtures through conftest.py at the narrowest scope**

Check: Are fixtures used by several test modules defined in the nearest common `conftest.py` instead of being duplicated, and do fixtures with `session` or `module` scope avoid returning mutable state that tests modify?
Why: Duplicated setup drifts apart; a broad-scope fixture mutated by one test leaks state into others (see [pytest: Sharing fixtures across multiple files](https://docs.pytest.org/en/stable/reference/fixtures.html#conftest-py-sharing-fixtures-across-multiple-files))
Fix: Move shared fixtures to the nearest common `conftest.py`; use function scope for mutable fixtures or return a fresh copy per test

**TEST-07 (SHOULD): Keep every test able to fail**

Check: Would each new or changed test fail if the behavior it covers were broken — no assertions on values the test itself set up, no assertions only on a mock's configured return value, and `skip`/`xfail` marks carrying a `reason` (with `strict=True` on `xfail` when the failure is known)?
Why: A test that cannot fail gives false confidence; an `xfail` that starts passing unnoticed hides a fixed or changed behavior (see [pytest: skip and xfail](https://docs.pytest.org/en/stable/how-to/skipping.html))
Fix: Assert on output computed by the code under test; give each skip or xfail a reason and use strict xfail
Note: ruff `flake8-pytest-style` (`PT`) reports pytest usage mistakes syntactically (fixture and marker style, broad `pytest.raises`). When validation output is supplied, take the status of those findings from it.
