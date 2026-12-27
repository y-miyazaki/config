#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

bats_require_minimum_version 1.5.0

# Tests for .github/actions/loop-execute/lib/internal/check_agent_report.sh

# Use cases:
# - check_agent_report_run accepts changed paths that contain spaces
# - check_agent_report_requires_check matches only the paths and commits modes
# - check_agent_report_run skips all checks when the report check is empty
# - check_agent_report_run accepts canonical apply output with matching git diff
# - check_agent_report_run accepts survey output with Candidates and Watch
# - check_agent_report_run accepts survey no-op without Candidates
# - check_agent_report_run accepts watch-only survey without Candidates
# - check_agent_report_reconcile_with_branch_diff appends missing branch-diff rows after table body
# - check_agent_report_reconcile_with_branch_diff skips commit-based changelog Changes tables
# - check_agent_report_run accepts changelog apply output without path rows in Changes
# - check_agent_report_run accepts a changed path whose basename starts with a header word
# - check_agent_report_run ignores multi-word header cells such as Commit range

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-execute/lib/internal/_init.sh"
    TEST_TMP="${BATS_TEST_TMPDIR}/check_agent_report"
    mkdir -p "${TEST_TMP}"
}

@test "check_agent_report_requires_check matches only the paths and commits modes" {
    for format in commits paths; do
        run check_agent_report_requires_check "${format}"
        [ "$status" -eq 0 ]
    done
    for format in "" none unknown-format changelog; do
        run check_agent_report_requires_check "${format}"
        [ "$status" -eq 1 ]
    done
}

@test "check_agent_report_run accepts canonical output with matching git diff" {
    local out="${TEST_TMP}/good.txt"
    cat > "${out}" << 'EOF'
# Refactor Result

## Overview

Refactor scan found duplicated diff logic; this run deduplicated one call.

## Summary

### Changes

| Target | What was wrong | What changed |
| ------ | -------------- | ------------ |
| `scripts/self/ai/sync_skill_lib.sh` | diff ran twice | capture once |

## Verification

| Check | Result |
| ----- | ------ |
| shellcheck | pass |
EOF
    run check_agent_report_run "${out}" $'scripts/self/ai/sync_skill_lib.sh\n' "paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_run accepts survey no-op without Candidates" {
    local out="${TEST_TMP}/survey-noop.txt"
    cat > "${out}" << 'EOF'
## Overview

No actionable CI failures after triage; no edits applied.

## Summary

EOF
    run check_agent_report_run "${out}" "" "paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_run accepts survey output without Verification" {
    local out="${TEST_TMP}/survey.txt"
    cat > "${out}" << 'EOF'
## Overview

Debt scan over abc..def found broken links in docs/guide; no edits applied.

## Summary

### Candidates

| Target | Evidence | Suggested approach | Priority |
| ------ | -------- | ------------------ | -------- |
| docs/guide/overview.md | broken link | update href | high |

### Watch

| Target | Evidence | Why not now |
| ------ | -------- | ----------- |
| scripts/foo.sh | TODO marker | low urgency |
EOF
    run check_agent_report_run "${out}" "" "paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_run accepts watch-only survey without Candidates" {
    local out="${TEST_TMP}/survey-watch-only.txt"
    cat > "${out}" << 'EOF'
## Overview

Infra flake on workflow lint; logged as Watch; no edits applied.

## Summary

### Watch

| Target | Evidence | Why not now |
| ------ | -------- | ----------- |
| ci/lint | runner timeout | infra flake |
EOF
    run check_agent_report_run "${out}" "" "paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_run rejects Deferred path still in branch diff" {
    local out="${TEST_TMP}/deferred-mismatch.txt"
    cat > "${out}" << 'EOF'
## Overview

Docs drift found stale inventory; updated specification only.

## Summary

### Changes

| File | What was wrong | What changed |
| ---- | -------------- | ------------ |
| docs/reference/specification.md | missing rows | added rows |

### Deferred

| File | Why deferred |
| ---- | ------------ |
| docs/index.md | no inventory table |

## Verification

| Check | Result |
| ----- | ------ |
| markdownlint | pass |
EOF
    run check_agent_report_run "${out}" $'docs/reference/specification.md\ndocs/index.md\n' "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"docs/index.md"* ]]
}

@test "check_agent_report_run rejects apply output with Candidates subsection" {
    local out="${TEST_TMP}/apply-candidates.txt"
    cat > "${out}" << 'EOF'
## Overview

Fixed docs/foo.md heading style.

## Summary

### Candidates

| Target | Evidence | Suggested approach | Priority |
| ------ | -------- | ------------------ | -------- |
| docs/foo.md | MD001 | fix heading | high |

### Changes

| Target | What was wrong | What changed |
| ------ | -------------- | ------------ |
| docs/foo.md | MD001 | fixed heading |

## Verification

| Check | Result |
| ----- | ------ |
| lint | pass |
EOF
    run check_agent_report_run "${out}" $'docs/foo.md\n' "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"must not include ### Candidates"* ]]
}

@test "check_agent_report_run rejects apply output with Watch subsection" {
    local out="${TEST_TMP}/apply-watch.txt"
    cat > "${out}" << 'EOF'
## Overview

Fixed docs/foo.md heading style.

## Summary

### Changes

| Target | What was wrong | What changed |
| ------ | -------------- | ------------ |
| docs/foo.md | MD001 | fixed heading |

### Watch

| Target | Evidence | Why not now |
| ------ | -------- | ----------- |
| docs/bar.md | stale | later |

## Verification

| Check | Result |
| ----- | ------ |
| lint | pass |
EOF
    run check_agent_report_run "${out}" $'docs/foo.md\n' "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"must not include ### Watch"* ]]
}

@test "check_agent_report_run rejects branch diff path missing from Changes table" {
    local out="${TEST_TMP}/missing-change.txt"
    cat > "${out}" << 'EOF'
## Overview

Updated one doc file.

## Summary

### Changes

| File | What was wrong | What changed |
| ---- | -------------- | ------------ |
| docs/a.md | stale | fixed |

## Verification

| Check | Result |
| ----- | ------ |
| markdownlint | pass |
EOF
    run check_agent_report_run "${out}" $'docs/a.md\ndocs/b.md\n' "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"docs/b.md"* ]]
}

@test "check_agent_report_run accepts a changed path whose basename starts with a header word" {
    # Regression guard: check_agent_report_extract_subsection_table_col1 used to prefix-match
    # header words (File/Target/Root/Check/...), so a real path like
    # Rootfs/entry.sh or Checker.sh was mistaken for a table header and
    # dropped — causing a false "missing from Changes table" rejection.
    local out="${TEST_TMP}/header-prefix-path.txt"
    cat > "${out}" << 'EOF'
## Overview

Refactored the rootfs entrypoint and checker script.

## Summary

### Changes

| Target | What was wrong | What changed |
| ------ | -------------- | ------------ |
| `Rootfs/entry.sh` | duplicated setup | deduplicated |
| `Checker.sh` | unused var | removed |

## Verification

| Check | Result |
| ----- | ------ |
| shellcheck | pass |
EOF
    run check_agent_report_run "${out}" $'Rootfs/entry.sh\nChecker.sh\n' "paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_run accepts changed paths that contain spaces" {
    local out="${TEST_TMP}/space.txt"
    cat > "${out}" << 'EOF'
## Overview

Updated two guides and one script.

## Summary

### Changes

| File | What was wrong | What changed |
| ---- | -------------- | ------------ |
| `docs/my file.md` | stale | updated |
| [docs/my guide.md](https://github.com/o/r/blob/main/docs/my%20guide.md) | stale | updated |
| `lib/a.sh` main | stale | updated |

### Deferred

| File | Why deferred |
| ---- | ------------ |
| docs/my other.md | later |

## Verification

| Check | Result |
| ----- | ------ |
| markdownlint | pass |
EOF
    run check_agent_report_run "${out}" $'docs/my file.md\ndocs/my guide.md\nlib/a.sh\n' "paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]

    run check_agent_report_run "${out}" $'docs/my file.md\ndocs/my guide.md\ndocs/my missing.md\nlib/a.sh\n' "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"docs/my missing.md"* ]]

    check_agent_report_reconcile_with_branch_diff "${out}" $'docs/my file.md\ndocs/my guide.md\ndocs/my missing.md\nlib/a.sh' "paths"
    [ "$(grep -c 'Updated in an earlier loop attempt' "${out}")" -eq 1 ]
    run check_agent_report_run "${out}" $'docs/my file.md\ndocs/my guide.md\ndocs/my missing.md\nlib/a.sh\n' "paths"
    [ "$status" -eq 0 ]
}

@test "check_agent_report_run ignores multi-word header cells in the Changes table" {
    local out="${TEST_TMP}/multiword-header.txt"
    cat > "${out}" << 'EOF'
## Overview

Fixed a script.

## Summary

### Changes

| Files modified | What was wrong | What changed |
| -------------- | -------------- | ------------ |
| `a.sh` | bug | fixed |

## Verification

| Check | Result |
| ----- | ------ |
| shellcheck | pass |
EOF
    run check_agent_report_run "${out}" $'a.sh\n' "paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_reconcile_with_branch_diff tolerates indented separator rows" {
    local out="${TEST_TMP}/reconcile-indented-sep.txt"
    cat > "${out}" << 'EOF'
## Overview

Fixed mkdocs strict link failure.

## Summary

### Changes

| Target | What was wrong | What changed |
 | ------ | -------------- | ------------ |
| `on-cd-mkdocs` / `build / build` | Strict MkDocs aborted | Pointed link at GitHub URL |

### Deferred

| Target | Why deferred |
| ------ | ------------ |
| — | None |

## Verification

| Check | Result |
| ----- | ------ |
| mkdocs build --strict | pass |
EOF
    check_agent_report_reconcile_with_branch_diff "${out}" $'docs/explanation/apm-package-design.md\n' "paths"
    run check_agent_report_run "${out}" $'docs/explanation/apm-package-design.md\n' "paths"
    [ "$status" -eq 0 ]
    # Placeholder row must follow existing data rows, not sit between header and separator.
    python3 - "${out}" << 'PY'
import re
import sys
from pathlib import Path

text = Path(sys.argv[1]).read_text(encoding="utf-8")
match = re.search(r"### Changes\n(.*?)\n### Deferred", text, re.S)
if not match:
    raise SystemExit("missing ### Changes section")
lines = match.group(1).splitlines()
header = sep = workflow = missing = None
for index, line in enumerate(lines):
    if "| Target | What was wrong |" in line:
        header = index
    elif header is not None and re.match(r"^\s*\|[-: ]+\|", line):
        sep = index
    elif "on-cd-mkdocs" in line:
        workflow = index
    elif "apm-package-design.md" in line:
        missing = index
if None in (header, sep, workflow, missing):
    raise SystemExit("expected header, separator, workflow row, and missing path row")
if not (header < sep < workflow < missing):
    raise SystemExit("Changes table row order is invalid")
PY
}

@test "check_agent_report_reconcile_with_branch_diff appends missing branch-diff rows" {
    local out="${TEST_TMP}/reconcile.txt"
    cat > "${out}" << 'EOF'
## Overview

Updated one doc file.

## Summary

### Changes

| File | What was wrong | What changed |
| ---- | -------------- | ------------ |
| docs/a.md | stale | fixed |

## Verification

| Check | Result |
| ----- | ------ |
| markdownlint | pass |
EOF
    check_agent_report_reconcile_with_branch_diff "${out}" $'docs/a.md\ndocs/b.md\n' "paths"
    run check_agent_report_run "${out}" $'docs/a.md\ndocs/b.md\n' "paths"
    [ "$status" -eq 0 ]
    grep -q 'docs/b.md' "${out}"
    # Placeholder row must follow existing data rows, not sit between header and separator.
    awk '
        /\| File \| What was wrong \| What changed \|/ { after_header = 1; next }
        after_header && /^\|[-: ]+\|/ { after_sep = 1; next }
        after_sep && /docs\/b\.md/ { found = 1 }
        END { exit !found }
    ' "${out}"
}

@test "check_agent_report_reconcile_with_branch_diff recognizes markdown link paths" {
    local out="${TEST_TMP}/reconcile-linked.txt"
    cat > "${out}" << 'EOF'
## Overview

Updated evaluation report.

## Summary

### Changes

| Target | What was wrong | What changed |
| ------ | -------------- | ------------ |
| [docs/report/agent-skills/2026-07-26-evaluation.md](https://github.com/example/config/blob/loop/docs-updater/docs/report/agent-skills/2026-07-26-evaluation.md) | stale counts | fixed |

## Verification

| Check | Result |
| ----- | ------ |
| markdownlint | pass |
EOF
    check_agent_report_reconcile_with_branch_diff "${out}" $'docs/report/agent-skills/2026-07-26-evaluation.md\n' "paths"
    run check_agent_report_run "${out}" $'docs/report/agent-skills/2026-07-26-evaluation.md\n' "paths"
    [ "$status" -eq 0 ]
    run ! grep -q 'Updated in an earlier loop attempt' "${out}"
}

@test "check_agent_report_normalize_path strips markdown link syntax" {
    run check_agent_report_normalize_path '[docs/a.md](https://github.com/org/repo/blob/main/docs/a.md)'
    [ "$status" -eq 0 ]
    [ "$output" = "docs/a.md" ]
}

@test "check_agent_report_reconcile_with_branch_diff skips changelog commit-based Changes table" {
    local out="${TEST_TMP}/reconcile-changelog.txt"
    cat > "${out}" << 'EOF'
## Overview

Added changelog entries.

## Summary

### Changes

| Commit | Type | Entry |
| ------ | ---- | ----- |
| ee4621c | chore | Unreleased / Changed — example |

### Skipped

| Commit | Why skipped |
| ------ | ----------- |
| — | None |

## Verification

| Check | Result |
| ----- | ------ |
| CHANGELOG.md structure | pass |
EOF
    check_agent_report_reconcile_with_branch_diff "${out}" $'CHANGELOG.md\n' "commits"
    run check_agent_report_run "${out}" $'CHANGELOG.md\n' "commits"
    [ "$status" -eq 0 ]
    run grep -q 'Updated in an earlier loop attempt' "${out}"
    [ "$status" -eq 1 ]
}

@test "check_agent_report_run accepts changelog apply output with commit rows only" {
    local out="${TEST_TMP}/changelog-apply.txt"
    cat > "${out}" << 'EOF'
## Overview

Processed commits since abc..def; added Unreleased bullets and promoted releases.

## Summary

### Changes

| Commit | Type | Entry |
| ------ | ---- | ----- |
| ee4621c | chore | Unreleased / Changed — example |
| (230 SHAs) | chore/feat | Promoted into 1.8.43–1.8.58 |

### Skipped

| Commit | Why skipped |
| ------ | ----------- |
| — | None |

## Verification

| Check | Result |
| ----- | ------ |
| CHANGELOG.md structure | pass |
EOF
    run check_agent_report_run "${out}" $'CHANGELOG.md\n' "commits"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_run rejects legacy Fixes Applied and Outcome sections" {
    local out="${TEST_TMP}/legacy.txt"
    cat > "${out}" << 'EOF'
## Overview

Loop done.

## Summary

### Fixes Applied

| File | Reason | Change |
| ---- | ------ | ------ |
| docs/a.md | stale | fix |

**Outcome:** fixed 1

## Verification

| Check | Result |
| ----- | ------ |
| lint | pass |
EOF
    run check_agent_report_run "${out}" $'docs/a.md\n' "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"Fixes Applied"* ]]
    [[ $output == *"Outcome"* ]]
}

@test "check_agent_report_run rejects survey output with Deferred subsection" {
    local out="${TEST_TMP}/survey-deferred.txt"
    cat > "${out}" << 'EOF'
## Overview

Survey only.

## Summary

### Candidates

| Target | Evidence | Suggested approach | Priority |
| ------ | -------- | ------------------ | -------- |
| docs/a.md | stale | fix | high |

### Deferred

| Target | Why deferred |
| ------ | ------------ |
| docs/b.md | later |
EOF
    run check_agent_report_run "${out}" "" "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"use ### Watch"* ]]
}

@test "check_agent_report_run rejects survey output with Skipped subsection" {
    local out="${TEST_TMP}/survey-skipped.txt"
    cat > "${out}" << 'EOF'
## Overview

Survey only.

## Summary

### Candidates

| Target | Evidence | Suggested approach | Priority |
| ------ | -------- | ------------------ | -------- |
| abc1234 | feat: add widget | add bullet | high |

### Skipped

| Target | Why skipped |
| ------ | ----------- |
| def5678 | chore only |
EOF
    run check_agent_report_run "${out}" "" "commits"
    [ "$status" -eq 1 ]
    [[ $output == *"must not include ### Skipped"* ]]
}

@test "check_agent_report_run rejects survey output with Verification section" {
    local out="${TEST_TMP}/survey-verif.txt"
    cat > "${out}" << 'EOF'
## Overview

Survey only.

## Summary

### Candidates

| Target | Evidence | Suggested approach | Priority |
| ------ | -------- | ------------------ | -------- |
| docs/a.md | stale | fix | high |

## Verification

| Check | Result |
| ----- | ------ |
| lint | pass |
EOF
    run check_agent_report_run "${out}" "" "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"must not include ## Verification"* ]]
}

@test "check_agent_report_run rejects survey output with branch diff" {
    local out="${TEST_TMP}/survey-diff.txt"
    cat > "${out}" << 'EOF'
## Overview

Survey only.

## Summary

### Candidates

| Target | Evidence | Suggested approach | Priority |
| ------ | -------- | ------------------ | -------- |
| docs/a.md | stale | fix | high |
EOF
    run check_agent_report_run "${out}" $'docs/a.md\n' "paths"
    [ "$status" -eq 1 ]
    [[ $output == *"Apply output must not include ### Candidates"* ]]
    [[ $output == *"Missing ### Changes under ## Summary while branch has file changes"* ]]
}

@test "check_agent_report_run skips all checks when the report check is empty" {
    local out="${TEST_TMP}/none.txt"
    printf '%s\n' '# Anything' 'not a fix report' > "${out}"
    run check_agent_report_run "${out}" $'docs/a.md\n' ""
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "check_agent_report_run flags depth tier labels but not option flags" {
    local out="${TEST_TMP}/tier.txt" text
    # shellcheck disable=SC2016 # literal backticks are the report text under test
    for text in '**O2**' '`O1`' 'O1/O2/O3' 'O2-level'; do
        printf '## Overview\n\nUsed %s here.\n\n## Summary\n\n' "${text}" > "${out}"
        run check_agent_report_run "${out}" "" "paths"
        [[ $output == *"depth tier label"* ]]
    done
    printf '## Overview\n\nBuilt with gcc -O2 flags.\n\n## Summary\n\n' > "${out}"
    run check_agent_report_run "${out}" "" "paths"
    [[ $output != *"depth tier label"* ]]
}
