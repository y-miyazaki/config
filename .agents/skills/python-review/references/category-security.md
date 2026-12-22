# Security (SEC)

**SEC-01 (MUST): Never pass untrusted input to a shell**

Check: Do `subprocess` calls with `shell=True`, `os.system()`, or `os.popen()` receive a command string built from variables (f-strings, `%`, `+`, `.format()`) that can carry external input?
Why: The shell interprets metacharacters in the string, so external input becomes arbitrary command execution; with `shell=False` (the default) arguments reach the child process verbatim (see [subprocess Security Considerations](https://docs.python.org/3/library/subprocess.html#security-considerations))
Fix: Pass an argument list with `shell=False`; put `--` before user-supplied positional arguments when the target command supports it; when a shell is unavoidable, quote each value with `shlex.quote()`
Note: ruff `flake8-bandit` (`S`) reports `shell=True` and `os.system` calls syntactically. When validation output is supplied, take the status from it; still trace whether the command string can carry external input.

**SEC-02 (MUST): Never deserialize or evaluate untrusted data with code-executing loaders**

Check: Is data from files, network, environment, or users passed to `pickle`/`shelve`/`marshal` loads, `yaml.load` with a loader other than `SafeLoader`, `eval()`, or `exec()`?
Why: These loaders can construct arbitrary objects or run code, so a crafted payload executes on load (see [pickle warning](https://docs.python.org/3/library/pickle.html))
Fix: Use `json`, `yaml.safe_load`, or `ast.literal_eval` for literals; keep `pickle` for data the process itself wrote to a location others cannot modify

**SEC-03 (SHOULD): Confine externally supplied paths to the intended base directory**

Check: When a path is built from external input (`base / name`, `os.path.join(base, name)`, archive member names), is the resolved result checked to stay inside the base directory, and does archive extraction use a safe filter?
Why: `..` components or an absolute component escape the base directory (an absolute component replaces the base in both `os.path.join` and `pathlib`), allowing reads or writes of arbitrary files; `tarfile` extraction defaults to the `data` filter only since Python 3.14 (see [tarfile extraction filters](https://docs.python.org/3/library/tarfile.html#tarfile-extraction-filter))
Fix: Resolve the joined path and reject it unless `resolved.is_relative_to(base.resolve())`; pass `filter="data"` to `tarfile` extraction on every supported Python version; validate `zipfile` member names before writing

**SEC-04 (MUST): Create temporary files securely**

Check: Are temporary files and directories created with `tempfile.mkstemp`, `NamedTemporaryFile`, `TemporaryFile`, or `TemporaryDirectory` — never with `tempfile.mktemp()` or a fixed or predictable name in a shared directory such as `/tmp`?
Why: Generating a name and creating the file in separate steps lets another process create or symlink that name first (see [tempfile deprecated functions](https://docs.python.org/3/library/tempfile.html#deprecated-functions-and-variables))
Fix: Use the `tempfile` functions that create the file atomically; use the context-manager forms so the file is removed on exit

**SEC-05 (SHOULD): Validate inputs at trust boundaries and parameterize queries**

Check: Are CLI arguments, environment variables, HTTP parameters, and file contents validated (type, range, allowlist) where they enter the program, and are SQL statements built with driver placeholders rather than string formatting?
Why: Unvalidated input reaches sinks deep in the code where its origin is no longer visible; formatted SQL enables injection
Fix: Parse and validate at the entry point into typed values; pass query parameters to `cursor.execute(sql, params)`

**SEC-06 (SHOULD): Mask secrets in logs, exceptions, and object representations**

Check: Are passwords, tokens, and keys kept out of log calls, exception messages, and `repr()` of objects that hold them?
Why: Logs and tracebacks are copied to CI output, monitoring systems, and bug reports with weaker access control
Fix: Log identifiers instead of secret values; exclude secret fields from `repr` (for example `dataclasses.field(repr=False)`)

**SEC-07 (SHOULD): Use the secrets module for tokens and keep TLS verification on**

Check: Are security tokens, passwords, and nonces generated with `secrets` (not `random`), and do HTTP and TLS clients keep certificate verification enabled (no `verify=False`, no unverified SSL context)?
Why: `random` is predictable and not meant for security; disabled verification allows man-in-the-middle attacks (see [random module warning](https://docs.python.org/3/library/random.html))
Fix: Use `secrets.token_urlsafe()` or `secrets.token_bytes()`; configure a CA bundle instead of disabling verification
