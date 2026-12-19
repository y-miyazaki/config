#!/usr/bin/env bats

# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/actionlint.sh
#
# Use cases:
# - a changed workflow file is passed to actionlint after `--`

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    HOOK="${ROOT}/.apm/packages/common-hooks-claude/.apm/hooks/scripts/actionlint.sh"
    REPO="${BATS_TEST_TMPDIR}/repo"
    STOP_JSON='{"hook_event_name":"Stop","stop_hook_active":false,"session_id":"s1"}'
    export TMPDIR="${BATS_TEST_TMPDIR}/state-tmp"
    mkdir -p "${TMPDIR}" "${BATS_TEST_TMPDIR}/bin" "${REPO}/.github/workflows"
    unset HOOK_BLOCK_LIMIT

    printf '#!/bin/bash\necho "ACTIONLINT: $*"\nexit 1\n' > "${BATS_TEST_TMPDIR}/bin/actionlint"
    chmod +x "${BATS_TEST_TMPDIR}/bin/actionlint"

    git -C "${REPO}" init -q
    git -C "${REPO}" config user.email "test@example.com"
    git -C "${REPO}" config user.name "test"
    printf 'x\n' > "${REPO}/readme.md"
    git -C "${REPO}" add .
    git -C "${REPO}" commit -q -m init
}

@test "a changed workflow file is passed to actionlint after --" {
    printf 'name: t\non: push\njobs: {}\n' > "${REPO}/.github/workflows/ci.yaml"
    run bash -c "cd '${REPO}' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH bash '${HOOK}' <<< '${STOP_JSON}'"
    [[ ${output} == *'ACTIONLINT: -- .github/workflows/ci.yaml'* ]]
}
