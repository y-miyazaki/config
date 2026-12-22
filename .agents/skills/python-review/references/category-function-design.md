# Function Design (FUNC)

**FUNC-01 (SHOULD): Split functions that mix I/O, parsing, and decision logic**

Check: Does a function both perform I/O (files, network, subprocess) and make decisions on the data, so the decision logic cannot be tested without the I/O?
Why: Mixed responsibilities make functions long, hard to test, and hard to reuse
Fix: Separate a pure function that takes values and returns a result from a thin I/O wrapper that gathers inputs and applies the result

**FUNC-02 (SHOULD): Keep import-time side effects out of modules**

Check: Does importing the module perform I/O, network calls, environment mutation, argument parsing, or logging configuration at module level, outside an `if __name__ == "__main__":` guard or an explicit entry function?
Why: Import-time side effects run during test collection and in every importer, cause slow or failing imports, and make behavior depend on import order
Fix: Move the work into a function (for example `main()`) called from the `__main__` guard or the CLI entry point

**FUNC-03 (SHOULD): Avoid module-level mutable state in library code**

Check: Do functions read or modify module-level mutable variables (`global` statements, module-level dicts or lists used as caches or registries) instead of receiving state through parameters or an object?
Why: Hidden shared state couples callers, leaks between tests, and breaks under threads
Fix: Pass state explicitly or hold it on an instance; use `functools.cache` for pure memoization
