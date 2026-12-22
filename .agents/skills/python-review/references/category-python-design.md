# Python Design (PY)

**PY-01 (SHOULD): Release resources with context managers**

Check: Are files, sockets, locks, database connections, and `subprocess.Popen` objects opened with `with` (or `contextlib.ExitStack`) rather than relying on a manual `close()` that an exception can skip?
Why: A resource left open on the error path leaks handles or locks and can leave buffered writes unflushed
Fix: Use `with open(...) as f:`; for a variable number of resources use `contextlib.ExitStack`; write custom cleanup as a context manager (`contextlib.contextmanager`)

**PY-02 (SHOULD): Use pathlib for path manipulation**

Check: Are paths built and inspected with `pathlib.Path` operations rather than string concatenation or slicing, and is one path style used within a module?
Why: String-built paths break on separators, trailing slashes, and platform differences; mixed styles force conversions back and forth
Fix: Use `Path(base) / name`, `.suffix`, `.parent`, `.resolve()`; convert to `str` only at the boundary of an API that requires it

**PY-03 (SHOULD): Model structured records with typed classes**

Check: Are records with a fixed set of fields passed across function or module boundaries as `dataclass`, `NamedTuple`, or `TypedDict` rather than as bare `dict` or positional `tuple`?
Why: Bare dicts and tuples hide the field set, so typos and reordered fields fail at runtime instead of at review or type-check time
Fix: Define a `@dataclass` (with `frozen=True` for value objects), `NamedTuple`, or `TypedDict` for parsed external data

**PY-04 (SHOULD): Prefer the standard library over hand-rolled code and new dependencies**

Check: Does the change hand-roll parsing, quoting, or algorithms that the standard library provides (`json`, `csv`, `shlex`, `argparse`, `itertools`, `functools`, `collections`), or add a third-party dependency for a few lines of standard-library code?
Why: Hand-rolled parsers miss edge cases the standard library handles; each dependency adds supply-chain and upgrade cost
Fix: Replace the hand-rolled code with the standard-library equivalent; add a dependency only when it removes substantial code or risk

**PY-05 (SHOULD): Report diagnostics through logging in library code**

Check: Does importable library code report diagnostics through a module logger (`logging.getLogger(__name__)`) instead of `print()` or writes to `sys.stdout`, leaving handler configuration to the application entry point?
Why: `print()` in a library mixes diagnostics with program output and cannot be filtered or redirected by the caller
Fix: Create a module-level logger and log at the right level; configure handlers only in the entry point (`if __name__ == "__main__":` or the CLI `main`)
