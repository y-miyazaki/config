#!/usr/bin/env bats
# shellcheck disable=SC2154

# Tests for scripts/terraform/deploy.sh
#
# Use cases:
# - parse_arguments accepts one directory
# - parse_arguments rejects an option after the directory, so it cannot be dropped before apply
# - parse_arguments rejects a second directory

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DEPLOY_SCRIPT="$(bats_workspace_root)/scripts/terraform/deploy.sh"

@test "parse_arguments accepts one directory" {
    run bash -c "source '${DEPLOY_SCRIPT}' && parse_arguments ./dir"
    [ "$status" -eq 0 ]
}

@test "parse_arguments rejects an option after the directory" {
    run bash -c "source '${DEPLOY_SCRIPT}' && parse_arguments ./dir --dry-run"
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option: --dry-run"* ]]
}

@test "parse_arguments rejects a second directory" {
    run bash -c "source '${DEPLOY_SCRIPT}' && parse_arguments ./a ./b"
    [ "$status" -ne 0 ]
    [[ $output == *"Unexpected argument: ./b"* ]]
}
