# Error Handling (ERR)

**ERR-01 (MUST): Never swallow exceptions silently**

Check: Does every `except` block re-raise, log, return an explicit error result, or carry a comment that justifies ignoring the exception — no `except: pass`, `except Exception: pass`, or `except ...: continue` that hides the failure, and no bare `except:` or `except BaseException:` that also catches `KeyboardInterrupt` and `SystemExit`?
Why: A swallowed exception turns a failure into wrong output that surfaces far from its cause and makes incidents hard to diagnose
Fix: Catch the specific exception, then handle, log with context, or re-raise; when ignoring is intended, use `contextlib.suppress(SpecificError)` or a comment stating why
Exclude: Do not flag best-effort cleanup whose failure cannot change the result (removing a temporary file, closing a read-only handle in a `finally`), or an optional-import fallback (`except ImportError`) that selects an alternative.
Note: ruff rule sets such as `flake8-bandit` (`S`), `flake8-blind-except` (`BLE`), and `pycodestyle` (`E`) report bare `except` and `try`-`except`-`pass` syntactically. When validation output is supplied, take the status of those findings from it; still evaluate broad handlers that return a silent fallback value.

**ERR-02 (SHOULD): Catch the narrowest exception and keep try blocks small**

Check: Does each `try` block wrap only the statements that can raise the handled exception, and does the `except` name the specific exception types expected there?
Why: A wide `try` around many statements catches unrelated bugs (for example a `KeyError` from a typo) and handles them as the expected failure
Fix: Move unrelated statements out of the `try` (use `else:` for code that runs on success); catch specific exception types

**ERR-03 (SHOULD): Preserve the cause when translating exceptions**

Check: When an `except` block raises a different exception, does it chain the original with `raise NewError(...) from err` (or `from None` when hiding the cause is deliberate)?
Why: Without explicit chaining the traceback reads as a failure during handling, and callers lose `__cause__` for diagnosis
Fix: Use `raise DomainError("context") from err`; define domain exception classes per failure mode instead of reusing generic ones
Note: ruff `flake8-bugbear` (`B`) reports `raise` without `from` inside `except`. When validation output is supplied, take the status from it.

**ERR-04 (SHOULD): Do not leak internals in user-facing error messages**

Check: Are tracebacks, SQL statements, file system paths, and internal identifiers kept out of messages returned to end users or API clients?
Why: Internal details give attackers clues and confuse users
Fix: Log the full exception server-side (`logger.exception`) and return a short, stable message or error code to the user

**ERR-05 (SHOULD): Set timeouts and bound retries on external calls**

Check: Do network requests, `subprocess` calls, queue reads, and lock acquisitions that can block set a timeout, and are retries bounded with backoff and limited to transient errors?
Why: A call without a timeout can hang a worker forever; unbounded retries amplify outages and repeat non-idempotent side effects
Fix: Pass `timeout=` (HTTP clients, `subprocess.run`, `Queue.get`, `Lock.acquire`); retry only transient errors with a maximum attempt count and backoff
