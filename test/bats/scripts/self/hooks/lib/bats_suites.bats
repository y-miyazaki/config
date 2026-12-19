#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/hooks/lib/bats_suites.sh
#
# Use cases:
# - find_hook_glob_suites returns suites whose header names a package hook script with a glob
# - find_hook_glob_suites returns nothing for a path that is not a package hook script
# - find_hook_glob_suites matches the script name literally, not as a regex

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    LIB="$(bats_workspace_root)/scripts/self/hooks/lib/bats_suites.sh"
    export BATS_SUITE_ROOT="${BATS_TEST_TMPDIR}/suites"
    mkdir -p "${BATS_SUITE_ROOT}"
    printf '#!/usr/bin/env bats\n# Tests for .apm/packages/foo-hooks-*/.apm/hooks/scripts/tool.sh\n' > "${BATS_SUITE_ROOT}/a.bats"
}

@test "find_hook_glob_suites matches the script name literally, not as a regex" {
    run bash -c 'source "$1"; find_hook_glob_suites .apm/packages/foo-hooks-claude/.apm/hooks/scripts/toolxsh' _ "${LIB}"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "find_hook_glob_suites returns nothing for a path that is not a package hook script" {
    run bash -c 'source "$1"; find_hook_glob_suites scripts/tool.sh' _ "${LIB}"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "find_hook_glob_suites returns suites whose header names a package hook script with a glob" {
    run bash -c 'source "$1"; find_hook_glob_suites .apm/packages/foo-hooks-claude/.apm/hooks/scripts/tool.sh' _ "${LIB}"
    [ "$status" -eq 0 ]
    [ "$output" = "${BATS_SUITE_ROOT}/a.bats" ]
}
