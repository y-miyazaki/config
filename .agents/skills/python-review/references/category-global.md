# Global / Base (G)

**G-01 (MUST): No secrets or production identifiers in source, logs, or fixtures**

Check: Are API keys, passwords, tokens, connection strings, or production hostnames/account IDs absent from source, test fixtures, sample configs, and log or exception messages?
Why: Committed secrets stay in VCS history and leak through forks, packages, and CI logs
Fix: Read secrets from the environment or a secret manager at runtime; use obviously fake values in fixtures; rotate any secret that was committed

**G-02 (MUST): Never use a mutable default argument that the function mutates, stores, or returns**

Check: Does any parameter default to a `list`, `dict`, `set`, or other mutable object that the function body mutates, stores on an object, or returns to the caller?
Why: A default value is evaluated once, when the function is defined, so state leaks between calls (see [Python tutorial: Default Argument Values](https://docs.python.org/3/tutorial/controlflow.html#default-argument-values))
Fix: Default to `None` and create the object inside the function; for dataclass fields use `field(default_factory=...)`
Note: ruff `flake8-bugbear` (`B`) reports mutable defaults syntactically. When validation output is supplied, take the status from it; still evaluate defaults the linter does not flag (custom mutable classes).

**G-03 (SHOULD): Use timezone-aware datetimes for stored, compared, or transmitted times**

Check: Are timestamps that are persisted, compared across processes, or sent over the wire created as aware datetimes (`datetime.now(timezone.utc)`), not naive values from `datetime.now()`, `datetime.utcnow()`, or `datetime.utcfromtimestamp()`?
Why: Naive datetimes are treated as local time by many `datetime` methods, so UTC values silently shift; `utcnow()` and `utcfromtimestamp()` are deprecated since Python 3.12 (see [datetime docs](https://docs.python.org/3/library/datetime.html#datetime.datetime.utcnow))
Fix: Create aware values with `datetime.now(timezone.utc)` or `datetime.fromtimestamp(ts, tz=timezone.utc)`; convert to local time only for display

**G-04 (SHOULD): Pass an explicit encoding to text-mode file and process I/O**

Check: Do `open()`, `Path.read_text()`, `Path.write_text()`, and `subprocess` calls with `text=True` that read or write persisted or exchanged data pass `encoding=` explicitly?
Why: The default text encoding depends on the Python version and on UTF-8 Mode; without UTF-8 Mode it is the platform locale encoding, so the same code reads or writes different bytes on different hosts (see [open()](https://docs.python.org/3/library/functions.html#open) and [PEP 597](https://peps.python.org/pep-0597/))
Fix: Pass `encoding="utf-8"` (or the format's documented encoding); use `encoding="locale"` only when the locale encoding is intended

**G-05 (SHOULD): Do not mutate a collection while iterating over it**

Check: Does a loop add or remove items of the `list`, `dict`, or `set` it iterates over?
Why: Removing from a list while iterating skips elements silently; changing a dict or set size during iteration raises `RuntimeError`
Fix: Iterate over a copy (`list(items)`), or build a new collection with a comprehension
