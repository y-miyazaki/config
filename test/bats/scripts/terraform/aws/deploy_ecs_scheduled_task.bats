#!/usr/bin/env bats
# shellcheck disable=SC2016 # mock bodies expand when the mock runs

# Tests for scripts/terraform/aws/deploy_ecs_scheduled_task.sh
#
# Use cases:
# - apply and diff pass -prune to ecschedule when the config sets a trackingId
# - apply and diff leave -prune out and warn when the config has no trackingId or an empty one
# - an invalid config stops before any ecschedule call

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DEPLOY_SCRIPT="$(bats_workspace_root)/scripts/terraform/aws/deploy_ecs_scheduled_task.sh"

setup() {
    export CALLS="${BATS_TEST_TMPDIR}/calls" CONFIG_JSON="" AWS_REGION=r
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATS_TEST_TMPDIR}/batch"
    : > "${CALLS}"
    printf '%s\n' '#!/bin/bash' 'echo 123456789012' > "${BATS_TEST_TMPDIR}/bin/aws"
    printf '%s\n' '#!/bin/bash' 'echo "${CONFIG_JSON}"' > "${BATS_TEST_TMPDIR}/bin/jsonnet"
    printf '%s\n' '#!/bin/bash' 'exit 0' > "${BATS_TEST_TMPDIR}/bin/ecspresso"
    # diff prints a change so apply goes on to the EventBridge rules
    printf '%s\n' '#!/bin/bash' 'echo "${*:3}" >> "${CALLS}"' 'echo "+changed"' > "${BATS_TEST_TMPDIR}/bin/ecschedule"
    chmod +x "${BATS_TEST_TMPDIR}/bin/"*
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# run_deploy <action> <config JSON>: run the script on the task directory with a fresh call log
run_deploy() {
    CONFIG_JSON="$2"
    : > "${CALLS}"
    run bash "${DEPLOY_SCRIPT}" -p "${BATS_TEST_TMPDIR}/batch" "$1"
}

@test "apply and diff leave -prune out and warn without a trackingId" {
    local config
    for config in '{"cluster":"prod"}' '{"trackingId":""}'; do
        run_deploy apply "${config}"
        [ "${status}" -eq 0 ]
        [ "$(cat "${CALLS}")" = $'diff -all -u\napply -all' ]
        [[ ${output} == *"batch: the ecschedule config has no trackingId"* ]]

        run_deploy diff "${config}"
        [ "${status}" -eq 0 ]
        [ "$(cat "${CALLS}")" = "diff -all" ]
        [[ ${output} == *"batch: the ecschedule config has no trackingId"* ]]
    done
}

@test "apply and diff pass -prune with a trackingId" {
    run_deploy apply '{"trackingId":"batch"}'
    [ "${status}" -eq 0 ]
    [ "$(cat "${CALLS}")" = $'diff -all -prune -u\napply -all -prune' ]
    [[ ${output} != *trackingId* ]]

    run_deploy diff '{"trackingId":"batch"}'
    [ "${status}" -eq 0 ]
    [ "$(cat "${CALLS}")" = "diff -all -prune" ]
}

@test "an invalid config stops before any ecschedule call" {
    run_deploy apply 'not json'
    [ "${status}" -ne 0 ]
    [ ! -s "${CALLS}" ]
}
