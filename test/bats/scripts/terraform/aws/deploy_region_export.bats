#!/usr/bin/env bats
# shellcheck disable=SC2016 # mock bodies expand when the mock runs

# Tests for scripts/terraform/aws/deploy_ecs_scheduled_task.sh
# Tests for scripts/terraform/aws/deploy_ecs_service.sh
# Tests for scripts/terraform/aws/deploy_sam.sh
#
# Use cases:
# - the region from --region or from the AWS config reaches the deploy tools through the environment

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

AWS_SCRIPTS="$(bats_workspace_root)/scripts/terraform/aws"

# Every CLI the scripts call is a mock: nothing reaches AWS
setup() {
    local tool
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATS_TEST_TMPDIR}/app"
    printf '%s\n' '#!/bin/bash' '[[ $* == "configure get region" ]] && { echo eu-west-1; exit 0; }' 'echo 123456789012' \
        > "${BATS_TEST_TMPDIR}/bin/aws"
    printf '%s\n' '#!/bin/bash' 'echo "{}"' > "${BATS_TEST_TMPDIR}/bin/jsonnet"
    for tool in ecschedule ecspresso sam; do
        printf '%s\n' '#!/bin/bash' 'echo "REGION=${AWS_REGION:-unset}"' > "${BATS_TEST_TMPDIR}/bin/${tool}"
    done
    chmod +x "${BATS_TEST_TMPDIR}/bin/"*
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
    unset AWS_REGION AWS_DEFAULT_REGION
}

@test "the region reaches the deploy tools through the environment" {
    local call script action
    for call in "deploy_ecs_scheduled_task diff" "deploy_ecs_service verify" "deploy_sam deploy"; do
        read -r script action <<< "${call}"
        run bash "${AWS_SCRIPTS}/${script}.sh" -e dev -p "${BATS_TEST_TMPDIR}/app" "${action}"
        [[ $output == *"REGION=eu-west-1"* && $output != *"REGION=unset"* ]]

        run bash "${AWS_SCRIPTS}/${script}.sh" -e dev -r us-west-2 -p "${BATS_TEST_TMPDIR}/app" "${action}"
        [[ $output == *"REGION=us-west-2"* && $output != *"REGION=unset"* ]]
    done
}
