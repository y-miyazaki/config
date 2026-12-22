# Code Standards (CODE)

**CODE-01 (SHOULD): Annotate public function signatures with type hints**

Check: Do new or changed public functions and methods annotate parameters and return types, using concrete types instead of `Any` where the type is known, when the module or repository already uses type hints?
Why: Unannotated public APIs hide contracts from callers and type checkers, so type errors surface at runtime
Fix: Add parameter and return annotations; narrow `Any` to the concrete type, a `Protocol`, or a `TypeVar`
Note: A type checker (for example mypy or pyright) enforces annotations only where the repository configures it. When its output is supplied, take the status of overlapping findings from it.

**CODE-02 (SHOULD): Document public modules, classes, and functions with docstrings**

Check: Do new public modules, classes, and functions carry a docstring that states the purpose and, where not obvious from the signature, arguments, return value, and raised exceptions, following the docstring style already used in the repository?
Why: Callers and reviewers rely on the docstring for the contract; missing contracts lead to misuse (see [PEP 257](https://peps.python.org/pep-0257/))
Fix: Add a one-line summary docstring, extended with Args/Returns/Raises sections in the repository's existing style when the contract is not obvious

**CODE-03 (SHOULD): Keep the public API explicit**

Check: Are module-internal helpers, constants, and attributes named with a leading underscore, and does the module keep `__all__` up to date when it defines one?
Why: Without a visible public/internal boundary, callers depend on internals and every refactor becomes a breaking change
Fix: Prefix internal names with `_`; update `__all__` when adding or removing public names

**CODE-04 (SHOULD): Use names that state intent and do not shadow built-ins**

Check: Do names describe the role of the value (not `data`, `tmp`, `res` for long-lived values), and do variables, parameters, and modules avoid shadowing built-ins or standard-library modules (`list`, `id`, `type`, `input`, a local `json.py`)?
Why: Vague names hide intent; shadowed built-ins and modules cause confusing errors far from the definition
Fix: Rename to a descriptive name; rename local modules that collide with standard-library module names
Note: ruff `flake8-builtins` (`A`) reports shadowed built-ins syntactically. When validation output is supplied, take the status from it.
