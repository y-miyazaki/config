#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/hooks/bats_pairing.sh
#
# Use cases:
# - find_unpaired reports a changed script with no suite header
# - find_unpaired reports a script whose suite exists but is unchanged
# - find_unpaired accepts a script whose suite is changed
# - find_unpaired skips generated copies and test files
# - main blocks once for an unpaired script and passes on the same set afterwards
# - find_unpaired skips skill script copies but pairs package source scripts and glob-named hook suites
# - find_unpaired uses the glob-header fallback only when no exact header names the script
# - main clears the seen state once nothing is unpaired
# - main stays silent when nothing is unpaired, stop_hook_active is true or a subagent runs

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

HOOK_SCRIPT="$(bats_workspace_root)/scripts/self/hooks/bats_pairing.sh"

setup() {
    REPO="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${REPO}/scripts" "${REPO}/test/bats/scripts"
    git -C "${REPO}" init -q
    git -C "${REPO}" config user.email t@example.com
    git -C "${REPO}" config user.name t
    printf '#!/bin/bash\n:\n' > "${REPO}/scripts/a.sh"
    printf '#!/usr/bin/env bats\n# Tests for scripts/a.sh\n' > "${REPO}/test/bats/scripts/a.bats"
    git -C "${REPO}" add -A
    git -C "${REPO}" commit -q -m init
}

_run() {
    run bash -c "cd '${REPO}' && $1"
}

@test "find_unpaired reports a changed script with no suite header" {
    printf '#!/bin/bash\n:\n' > "${REPO}/scripts/b.sh"
    _run "source '${HOOK_SCRIPT}' </dev/null && find_unpaired scripts/b.sh"
    [ "$status" -eq 0 ]
    [[ $output == *'scripts/b.sh: no suite'* ]]
}

@test "find_unpaired reports a script whose suite exists but is unchanged" {
    _run "source '${HOOK_SCRIPT}' </dev/null && find_unpaired scripts/a.sh"
    [ "$status" -eq 0 ]
    [[ $output == *'scripts/a.sh: suite not changed'* ]]
}

@test "find_unpaired accepts a script whose suite is changed" {
    printf '# more\n' >> "${REPO}/test/bats/scripts/a.bats"
    _run "source '${HOOK_SCRIPT}' </dev/null && find_unpaired scripts/a.sh"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "find_unpaired skips generated copies and test files" {
    _run "source '${HOOK_SCRIPT}' </dev/null && find_unpaired .claude/hooks/x.sh .cursor/x.sh test/bats/support/y.bash apm_modules/z.sh .apm/packages/p/.apm/skills/s/scripts/lib/v.sh .apm/packages/p/.apm/skills/s/scripts/validate.sh"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "main blocks once for an unpaired script and passes on the same set afterwards" {
    printf '# change\n' >> "${REPO}/scripts/a.sh"
    _run "bash '${HOOK_SCRIPT}' </dev/null"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | jq -r .decision)" = "block" ]
    _run "bash '${HOOK_SCRIPT}' </dev/null"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "main stays silent when nothing changed or stop_hook_active is true" {
    _run "bash '${HOOK_SCRIPT}' </dev/null"
    [ -z "$output" ]
    printf '# change\n' >> "${REPO}/scripts/a.sh"
    _run "printf '{\"stop_hook_active\":true}' | bash '${HOOK_SCRIPT}'"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "main stays silent while a subagent runs and reports afterwards" {
    printf '# change\n' >> "${REPO}/scripts/a.sh"
    _run "printf '{\"background_tasks\":[{\"type\":\"subagent\",\"status\":\"running\"}]}' | bash '${HOOK_SCRIPT}'"
    [ -z "$output" ]
    _run "bash '${HOOK_SCRIPT}' </dev/null"
    [ -n "$output" ]
}

@test "main clears the seen state once nothing is unpaired" {
    printf '# change\n' >> "${REPO}/scripts/a.sh"
    _run "bash '${HOOK_SCRIPT}' </dev/null"
    [ -f "${REPO}/.claude/tmp/bats-pairing-seen" ]
    git -C "${REPO}" checkout -q scripts/a.sh
    _run "bash '${HOOK_SCRIPT}' </dev/null"
    [ ! -f "${REPO}/.claude/tmp/bats-pairing-seen" ]
}

@test "find_unpaired pairs package source scripts and glob-named hook suites" {
    mkdir -p "${REPO}/.apm/packages/p/.apm/skills/s/scripts" "${REPO}/.apm/packages/h-claude/.apm/hooks/scripts"
    printf ':\n' > "${REPO}/.apm/packages/p/.apm/skills/s/scripts/own.sh"
    printf ':\n' > "${REPO}/.apm/packages/h-claude/.apm/hooks/scripts/g.sh"
    printf '#!/usr/bin/env bats\n# Tests for .apm/packages/h-*/.apm/hooks/scripts/g.sh\n' > "${REPO}/test/bats/scripts/g.bats"
    git -C "${REPO}" add -A
    git -C "${REPO}" commit -q -m more
    printf '# c\n' >> "${REPO}/.apm/packages/p/.apm/skills/s/scripts/own.sh"
    printf '# c\n' >> "${REPO}/.apm/packages/h-claude/.apm/hooks/scripts/g.sh"
    _run "source '${HOOK_SCRIPT}' </dev/null && find_unpaired .apm/packages/p/.apm/skills/s/scripts/own.sh .apm/packages/h-claude/.apm/hooks/scripts/g.sh"
    [[ $output == *'own.sh: no suite'* ]]
    [[ $output == *'g.sh: suite not changed'* ]]
}

@test "find_unpaired uses the glob-header fallback only when no exact header names the script" {
    mkdir -p "${REPO}/.apm/packages/h-claude/.apm/hooks/scripts"
    printf ':\n' > "${REPO}/.apm/packages/h-claude/.apm/hooks/scripts/e.sh"
    printf '#!/usr/bin/env bats\n# Tests for .apm/packages/h-claude/.apm/hooks/scripts/e.sh\n' > "${REPO}/test/bats/scripts/exact.bats"
    printf '#!/usr/bin/env bats\n# Tests for .apm/packages/h-*/.apm/hooks/scripts/e.sh\n' > "${REPO}/test/bats/scripts/glob.bats"
    git -C "${REPO}" add -A
    git -C "${REPO}" commit -q -m exact
    printf '# c\n' >> "${REPO}/.apm/packages/h-claude/.apm/hooks/scripts/e.sh"
    printf '# c\n' >> "${REPO}/test/bats/scripts/exact.bats"
    _run "source '${HOOK_SCRIPT}' </dev/null && find_unpaired .apm/packages/h-claude/.apm/hooks/scripts/e.sh"
    [ -z "$output" ]
}
