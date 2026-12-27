#!/usr/bin/env bats

# Tests for scripts/db/run_schemaspy.sh
#
# Use cases:
# - validate_parameters refuses verify-full, which can never match the localhost tunnel, and points to verify-ca
# - validate_parameters accepts every other documented SSL mode and refuses an unknown one

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

SCRIPT="$(bats_workspace_root)/scripts/db/run_schemaspy.sh"

# Run validate_parameters with one SSL mode; $1 SSL mode
run_validate() {
    run bash -c "source '${SCRIPT}'; ENVIRONMENT=dev; DB_NAME=app; SSL_MODE='$1'; validate_parameters"
}

@test "validate_parameters accepts require, verify-ca and disable" {
    local mode
    for mode in require verify-ca disable; do
        run_validate "${mode}"
        [ "$status" -eq 0 ]
    done
}

@test "validate_parameters refuses an unknown ssl mode" {
    run_validate prefer
    [ "$status" -ne 0 ]
    [[ $output == *"Invalid --ssl-mode"* ]]
}

@test "validate_parameters refuses verify-full and points to verify-ca" {
    run_validate verify-full
    [ "$status" -ne 0 ]
    [[ $output == *"localhost"*"verify-ca"* ]]
}
