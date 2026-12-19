#!/usr/bin/env bats

# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/markdown_link_check.sh
#
# Use cases:
# - a changed Markdown file is passed to markdown-link-check after `--`, so a name starting with `-` is not read as an option

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    HOOK="${ROOT}/.apm/packages/common-hooks-claude/.apm/hooks/scripts/markdown_link_check.sh"
    REPO="${BATS_TEST_TMPDIR}/repo"
    STOP_JSON='{"hook_event_name":"Stop","stop_hook_active":false,"session_id":"s1"}'
    export TMPDIR="${BATS_TEST_TMPDIR}/state-tmp"
    mkdir -p "${TMPDIR}" "${BATS_TEST_TMPDIR}/bin" "${REPO}"
    unset HOOK_BLOCK_LIMIT

    printf '#!/bin/bash\necho "MLC: $*"\nexit 1\n' > "${BATS_TEST_TMPDIR}/bin/markdown-link-check"
    chmod +x "${BATS_TEST_TMPDIR}/bin/markdown-link-check"

    git -C "${REPO}" init -q
    git -C "${REPO}" config user.email "test@example.com"
    git -C "${REPO}" config user.name "test"
    printf 'x\n' > "${REPO}/readme.txt"
    git -C "${REPO}" add .
    git -C "${REPO}" commit -q -m init
}

@test "a changed markdown file is passed to markdown-link-check after --" {
    printf '# t\n' > "${REPO}/-x.md"
    run bash -c "cd '${REPO}' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH bash '${HOOK}' <<< '${STOP_JSON}'"
    [[ ${output} == *'MLC: -- -x.md'* ]]
}
