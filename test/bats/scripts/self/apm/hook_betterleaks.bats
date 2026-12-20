#!/usr/bin/env bats

# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/betterleaks.sh
#
# Use cases:
# - a changed file whose name starts with `-` is copied into the scan directory instead of failing as an option
# - the scan redacts findings and honors the `pragma: allowlist secret` marker

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    HOOK="${ROOT}/.apm/packages/common-hooks-claude/.apm/hooks/scripts/betterleaks.sh"
    REPO="${BATS_TEST_TMPDIR}/repo"
    STOP_JSON='{"hook_event_name":"Stop","stop_hook_active":false,"session_id":"s1"}'
    export TMPDIR="${BATS_TEST_TMPDIR}/state-tmp"
    mkdir -p "${TMPDIR}" "${BATS_TEST_TMPDIR}/bin" "${REPO}"
    unset HOOK_BLOCK_LIMIT

    # Stub that lists the files copied into the scan directory, then fails so the hook reports them
    cat > "${BATS_TEST_TMPDIR}/bin/betterleaks" << 'STUB'
#!/bin/bash
[[ $1 == fs ]] && src=$2
echo "BETTERLEAKS: $(cd "${src}" && find . -type f | sort | tr '\n' ' ')"
exit 1
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/betterleaks"

    git -C "${REPO}" init -q
    git -C "${REPO}" config user.email "test@example.com"
    git -C "${REPO}" config user.name "test"
    printf 'x\n' > "${REPO}/readme.txt"
    git -C "${REPO}" add .
    git -C "${REPO}" commit -q -m init
}

@test "a changed file starting with a dash is copied into the scan directory" {
    printf 'a=1\n' > "${REPO}/-x.txt"
    run bash -c "cd '${REPO}' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH bash '${HOOK}' <<< '${STOP_JSON}'"
    [[ ${output} == *'BETTERLEAKS: ./-x.txt'* ]]
}

@test "scan redacts findings and honors the allowlist pragma marker" {
    printf 'a=1\n' > "${REPO}/a.txt"
    printf '#!/bin/bash\necho "ARGS: $*"\nexit 1\n' > "${BATS_TEST_TMPDIR}/bin/betterleaks"
    run bash -c "cd '${REPO}' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH bash '${HOOK}' <<< '${STOP_JSON}'"
    [[ ${output} == *'--redact'* ]]
    [[ ${output} == *"--allow-signature pragma: allowlist secret"* ]]
}
