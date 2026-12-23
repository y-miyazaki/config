# shell-script-review fixtures

Synthetic set for skill-tuner. Rule ids refer to the `shell-script-review` checklist. Line ranges live in `fixtures.json` only; recompute them after any edit to a source.

## Layout

| Fixture | Split   | Kind     | File                                | Items | Guards |
| ------- | ------- | -------- | ----------------------------------- | ----- | ------ |
| d1      | dev     | seeded   | `dev/d1/rotate_backups.sh.txt`      | 12    | 2      |
| d2      | dev     | seeded   | `dev/d2/sync_assets.sh.txt`         | 10    | 2      |
| d3      | dev     | negative | `dev/d3/prune_snapshots.sh.txt`     | 0     | 13     |
| h1      | holdout | seeded   | `holdout/h1/deploy_release.sh.txt`  | 9     | 2      |
| h2      | holdout | seeded   | `holdout/h2/retry.sh.txt`           | 5     | 1      |
| h3      | holdout | negative | `holdout/h3/archive_uploads.sh.txt` | 0     | 12     |

`d2` line 214 carries `# shellcheck disable=SC2086` so lint hooks accept the seeded unquoted `rm -rf` (d2-D8); it does not justify the expansion. Every source passes `bash -n` after the `.txt` suffix is stripped. `h2` is a sourced library; the others are entry scripts.

## Seeded defects

| Id     | Rule              | Failure scenario                                                                                                       |
| ------ | ----------------- | ---------------------------------------------------------------------------------------------------------------------- |
| d1-D1  | SEC-07            | No `umask`; database dumps are written with the inherited (often 022) mode                                             |
| d1-D2  | SEC-06            | `BACKUP_HOME` unset gives `BACKUP_ROOT=/archives`; prune then deletes there                                            |
| d1-D3  | G-02              | Database password hardcoded as `export MYSQL_PWD="..."`, so it is in the file and in git history                       |
| d1-D4  | SEC-04            | Fixed `/tmp/rotate_backups` scratch dir: symlink attack, never cleaned (no trap)                                       |
| d1-D5  | LOG-02            | `MYSQL_PWD` value echoed to stderr in the progress line                                                                |
| d1-D6  | DEP-01            | `mysqldump` and `aws` used without a `command -v` check                                                                |
| d1-D7  | ERR-02            | `gzip ... \|\| true`: a failed compress leaves a truncated archive that is uploaded and linked                         |
| d1-D8  | CODE-01           | `count` is a global set inside `prune_archives`                                                                        |
| d1-D9  | SEC-02 / SEC-01   | `eval` of a find command built from the user's `--pattern` (`'*; rm -rf ~'`)                                           |
| d1-D10 | ERR-03            | "upload failed" names neither archive nor bucket                                                                       |
| d1-D11 | G-04              | Second run: `latest.sql.gz` exists, `ln -s` fails, `set -e` aborts before pruning                                      |
| d1-D12 | LOG-01            | Error message written to stdout                                                                                        |
| d2-D1  | DOC-01            | Header has no Design Rules section                                                                                     |
| d2-D2  | G-01              | `source "lib/log.sh"` resolves against the caller's working directory, not `SCRIPT_DIR`                                |
| d2-D3  | DOC-03            | `LOCK_TIMEOUT` has no purpose/unit comment                                                                             |
| d2-D4  | G-03              | `release_lock` defined before `acquire_lock` (functions not a-z)                                                       |
| d2-D5  | AP-03 / DOC-02    | `fix_ownership` doc block has no `Globals:` though it reads `WEB_USER`                                                 |
| d2-D6  | ERR-01 / ERR-04   | `mktemp` file never removed; lock dir left behind on any failure, so later runs time out                               |
| d2-D7  | SEC-01 / SEC-03   | `--site ../../etc` makes `rsync --delete` mirror into `/etc`                                                           |
| d2-D8  | SEC-02            | Unquoted `rm -rf ${target}/.cache`: `--site "a b"` deletes `b/.cache` relative to the working directory                |
| d2-D9  | SEC-05            | `chown -R` without an EUID check: a non-root run fails after the files were already published                          |
| d2-D10 | FUNC-03           | `main "$@"` without the `BASH_SOURCE` entry guard; sourcing the file runs it                                           |
| h1-D1  | FUNC-01 / FUNC-02 | `parse_arguments` has no `-h/--help`, and there is no `show_usage`                                                     |
| h1-D2  | LOG-01            | `die` writes errors to stdout                                                                                          |
| h1-D3  | LOG-02            | `DEBUG=1` turns on `set -x`, which traces the `Authorization: Bearer` header of both `curl` calls                      |
| h1-D4  | SEC-04            | Fixed `/tmp/app-release.tar.gz*` paths: another user can pre-create or swap them                                       |
| h1-D5  | ERR-02            | `sha256sum --check ... \|\| true`: a checksum mismatch is ignored and the tarball is installed                         |
| h1-D6  | CODE-01           | `staging` is a global set inside `install_release`                                                                     |
| h1-D7  | SEC-01 / SEC-03   | `--release ..` makes `rm -rf /opt/app/releases/..` delete `/opt/app`                                                   |
| h1-D8  | SEC-05            | No root check before writing `/opt` and `systemctl restart`; a non-root run fails half-deployed                        |
| h1-D9  | G-04              | `ln -s` without `-fn`: from the second deploy on, the link is created inside the old release and `current` never moves |
| h2-D1  | AP-01             | Sourced library sets `set -euo pipefail` (changes the caller's options) and carries `main` plus an entry guard         |
| h2-D2  | AP-03 / DOC-02    | `retry_command` doc block has no `Globals:` though it reads `RETRY_MAX_DELAY`                                          |
| h2-D3  | CODE-01           | `attempt` is a global and clobbers a caller variable of the same name                                                  |
| h2-D4  | SEC-02            | `eval "$*"` re-parses the arguments: spaces split, `;` and `$(...)` in an argument execute                             |
| h2-D5  | ERR-03            | "giving up" names neither the command nor the attempt count                                                            |

Not covered (cannot be judged from a single file): TEST-00, TEST-01, AP-02, AP-04; also CODE-02 and ERR-05 have no seeded item (ERR-05 has near misses).

## Guards and why they are correct

Seeded-file guards:

- d1-G1: `check_inputs` validates `--database` and `--keep` with anchored regexes before use (SEC-01).
- d1-G2: loop over a quoted array, `rm -f --` (SEC-02).
- d2-G1: `set +e` / `set -e` around `diff`, status branched explicitly with a comment (ERR-05).
- d2-G2: rsync options in an array expanded as `"${rsync_args[@]}"` (SEC-02).
- h1-G1: `command -v` loop with stderr error (DEP-01, LOG-01).
- h1-G2: `umask 027` (SEC-07).
- h2-G1: backoff doubling capped by `RETRY_MAX_DELAY` (correct arithmetic, quoted).

Negative `d3` (`prune_snapshots.sh`): header, function docs, a-z order, `main` + guard, `umask 027` are all present.

- G1: `SCRIPT_DIR` plus `# shellcheck source=/dev/null` on a `SCRIPT_DIR`-relative source (G-01).
- G2: `GZIP_FLAGS` is a readonly constant; `WEBHOOK_URL` is taken from the environment with a default and validated in G6 (SEC-06).
- G3: name restricted to `[A-Za-z0-9._-]`, `.` and `..` rejected (SEC-01).
- G4: `realpath -e` plus prefix check stops symlink escapes (SEC-03); `local dir` is declared apart so the status is checked.
- G5: write-permission check before deleting (SEC-05).
- G6: webhook must be `https://` (SEC-06).
- G7: cleanup only removes a non-empty, existing `WORK_DIR` (ERR-04).
- G8: `set +e` around `gzip -t`, documented; a complete archive is kept and a partial one is redone, so re-runs are safe (ERR-05, G-04).
- G9: unquoted `${GZIP_FLAGS}` with a comment and `# shellcheck disable=SC2086`: intended splitting of a constant (SEC-02 near miss).
- G10: `find -print0` into a file in the scratch dir, `read -r -d ''` loop; `KEEP_DAYS` validated (SEC-02, ERR-02).
- G11: only the webhook host is logged; the credential-bearing path is not (LOG-02).
- G12: `command -v` loop (DEP-01).
- G13: `mktemp -d`, `trap cleanup EXIT`, INT/TERM traps that exit so EXIT cleanup runs (SEC-04, ERR-01).

Negative `h3` (`archive_uploads.sh`): same structure, no `SCRIPT_DIR` because it sources nothing and uses absolute paths only (G-01 allows omitting it; stated under Design Rules).

- G1: `set -euo pipefail`, `umask 027` (SEC-07).
- G2: refuses `EUID == 0` on purpose; the files belong to a service account (SEC-05).
- G3: tenant restricted to `[a-z0-9-]+` (SEC-01, SEC-03).
- G4: rejects a symlinked or missing tenant directory (SEC-03).
- G5: token presence checked; never echoed (SEC-06, G-02).
- G6: cleanup (ERR-04).
- G7: `set +e` around `cmp -s`, status 0/1/other handled; read errors stop the run (ERR-05, ERR-02).
- G8: curl options in an array; the bearer header is written by the `printf` builtin to a file in the 0700 scratch dir and passed as `--header @file`, so the token never appears in `ps` or logs (LOG-02, SEC-02).
- G9: NUL-delimited read loop; deletion happens only after the upload succeeded (G-04).
- G10: `mktemp -d` and traps (SEC-04, ERR-01).
- G11: `find` inside a subshell `cd`, tar with `--null --files-from` (SEC-02).
- G12: `command -v` loop (DEP-01).

## Bias

Authored by the same model family that may run the executors, and the author read the skill's rules (requested by the caller, contrary to the "do not let the author read the target skill" guidance in skill-tuner `category-fixtures.md`). All fixtures are `synthetic`.
