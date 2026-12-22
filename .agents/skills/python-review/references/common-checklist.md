# Python Review Checklist

## Code Standards (CODE)

- CODE-01 (SHOULD): Annotate public function signatures with type hints
- CODE-02 (SHOULD): Document public modules, classes, and functions with docstrings
- CODE-03 (SHOULD): Keep the public API explicit
- CODE-04 (SHOULD): Use names that state intent and do not shadow built-ins

## Error Handling (ERR)

- ERR-01 (MUST): Never swallow exceptions silently
- ERR-02 (SHOULD): Catch the narrowest exception and keep try blocks small
- ERR-03 (SHOULD): Preserve the cause when translating exceptions
- ERR-04 (SHOULD): Do not leak internals in user-facing error messages
- ERR-05 (SHOULD): Set timeouts and bound retries on external calls

## Function Design (FUNC)

- FUNC-01 (SHOULD): Split functions that mix I/O, parsing, and decision logic
- FUNC-02 (SHOULD): Keep import-time side effects out of modules
- FUNC-03 (SHOULD): Avoid module-level mutable state in library code

## Global / Base (G)

- G-01 (MUST): No secrets or production identifiers in source, logs, or fixtures
- G-02 (MUST): Never use a mutable default argument that the function mutates, stores, or returns
- G-03 (SHOULD): Use timezone-aware datetimes for stored, compared, or transmitted times
- G-04 (SHOULD): Pass an explicit encoding to text-mode file and process I/O
- G-05 (SHOULD): Do not mutate a collection while iterating over it

## Python Design (PY)

- PY-01 (SHOULD): Release resources with context managers
- PY-02 (SHOULD): Use pathlib for path manipulation
- PY-03 (SHOULD): Model structured records with typed classes
- PY-04 (SHOULD): Prefer the standard library over hand-rolled code and new dependencies
- PY-05 (SHOULD): Report diagnostics through logging in library code

## Security (SEC)

- SEC-01 (MUST): Never pass untrusted input to a shell
- SEC-02 (MUST): Never deserialize or evaluate untrusted data with code-executing loaders
- SEC-03 (SHOULD): Confine externally supplied paths to the intended base directory
- SEC-04 (MUST): Create temporary files securely
- SEC-05 (SHOULD): Validate inputs at trust boundaries and parameterize queries
- SEC-06 (SHOULD): Mask secrets in logs, exceptions, and object representations
- SEC-07 (SHOULD): Use the secrets module for tokens and keep TLS verification on

## Testing (TEST)

- TEST-00 (MUST): Add or update pytest tests in the same change as behavior
- TEST-01 (SHOULD): Parametrize cases that share setup and differ only by inputs
- TEST-02 (MUST): Isolate tests from the host and from each other
- TEST-03 (SHOULD): Assert specific outcomes
- TEST-04 (SHOULD): Mock only at external boundaries, where the name is looked up
- TEST-05 (SHOULD): Inject time, randomness, and environment into the code under test
- TEST-06 (SHOULD): Share fixtures through conftest.py at the narrowest scope
- TEST-07 (SHOULD): Keep every test able to fail
