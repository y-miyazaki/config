#!/usr/bin/env bats

# Tests for scripts/nodejs/test_local.sh
#
# Use cases:
# - one module name reaches the module validation
# - a second argument or an unknown option stops before the module is validated or built

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

SCRIPT="$(bats_workspace_root)/scripts/nodejs/test_local.sh"

# Run main up to the module validation, before any docker command
run_main() {
    # shellcheck disable=SC2016 # expanded by the inner shell
    run bash -c 'source "$1"; shift
        require_dependencies() { :; }
        validate_module() { echo "REACHED $1"; exit 0; }
        main "$@"' _ "${SCRIPT}" "$@"
}

@test "main accepts one module name" {
    run_main my_module
    [ "$status" -eq 0 ]
    [[ $output == *"REACHED my_module"* ]]
}

@test "main refuses a second argument and an unknown option" {
    run_main my_module other
    [ "$status" -ne 0 ]
    [[ $output == *"Unexpected argument: other"* && $output != *"REACHED"* ]]

    run_main --bogus
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option: --bogus"* && $output != *"REACHED"* ]]
}
