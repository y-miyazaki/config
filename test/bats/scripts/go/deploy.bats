#!/usr/bin/env bats

# Tests for scripts/go/deploy.sh
#
# Use cases:
# - one valid stage runs the deployment steps
# - a second argument or an option in place of the stage stops before any deployment step

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

SCRIPT="$(bats_workspace_root)/scripts/go/deploy.sh"

# Run main with every deployment step stubbed, so a regression never starts a real deployment
run_main() {
    # shellcheck disable=SC2016 # expanded by the inner shell
    run bash -c 'source "$1"; shift
        validate_arguments() { :; }
        require_dependencies() { echo "REQUIRED $*"; }
        install_dependencies() { :; }
        build_project() { :; }
        deploy_to_aws() { echo "DEPLOYED $1"; }
        main "$@"' _ "${SCRIPT}" "$@"
}

@test "main deploys one valid stage" {
    run_main dev
    [ "$status" -eq 0 ]
    [[ $output == *"REQUIRED make npm"* && $output == *"DEPLOYED dev"* ]]
}

@test "main refuses a second argument and an option in place of the stage" {
    run_main dev --dry-run
    [ "$status" -ne 0 ]
    [[ $output == *"Unexpected argument: --dry-run"* && $output != *"DEPLOYED"* ]]

    run_main --dry-run
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option: --dry-run"* && $output != *"DEPLOYED"* ]]
}
