#!/usr/bin/env bats

# Tests for scripts/terraform/aws/upload_ecr.sh
#
# Use cases:
# - authenticate_ecr prints the registry URL in dry-run mode without calling aws or docker

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

@test "authenticate_ecr prints the registry URL in dry-run mode without logging in" {
    # shellcheck disable=SC2016 # expanded by the inner shell
    run bash -c 'source "$1"
        get_aws_account_id() { echo 123456789012; }
        aws() { echo "CALLED aws" >&2; }
        docker() { echo "CALLED docker" >&2; }
        DRY_RUN=true VERBOSE=false AWS_REGION=eu-west-1
        authenticate_ecr' _ "$(bats_workspace_root)/scripts/terraform/aws/upload_ecr.sh"
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "123456789012.dkr.ecr.eu-west-1.amazonaws.com" ]
    [[ $output != *"CALLED"* ]]
}
