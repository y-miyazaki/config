#!/usr/bin/env bats
# shellcheck disable=SC2016 # mock bodies expand when the mock runs

# Tests for scripts/terraform/aws/deploy_ecs_scheduled_task.sh
# Tests for scripts/terraform/aws/deploy_ecs_service.sh
#
# Use cases:
# - deploy and apply set the configured retention on the task log group, even when nothing else changed
# - a config without log_retention_days leaves CloudWatch Logs untouched
# - an existing log group is not an error; any other CloudWatch Logs failure stops the deploy

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

AWS_SCRIPTS="$(bats_workspace_root)/scripts/terraform/aws"
CONFIG='{"log_retention_days":14,"task":{"container_definitions":{"log_configuration":{"options":{"log_group":"/aws/ecs/x"}}}}}'

setup() {
    local tool app="${BATS_TEST_TMPDIR}/ecs/kind/app"
    export CALLS="${BATS_TEST_TMPDIR}/calls" CONFIG_JSON="${CONFIG}" AWS_REGION=r CREATE_ERROR="" PUT_STATUS=0
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${app}" "${BATS_TEST_TMPDIR}/ecs/templates"
    touch "${BATS_TEST_TMPDIR}/ecs/templates/scheduled-task-config.entry.jsonnet"
    : > "${CALLS}"
    printf '%s\n' '#!/bin/bash' \
        'case "$1 $2" in' \
        '"logs create-log-group") echo "$*" >> "${CALLS}"; [[ -z ${CREATE_ERROR} ]] || { echo "${CREATE_ERROR}" >&2; exit 254; } ;;' \
        '"logs put-retention-policy") echo "$*" >> "${CALLS}"; exit "${PUT_STATUS}" ;;' \
        '*) echo 123456789012 ;;' \
        'esac' > "${BATS_TEST_TMPDIR}/bin/aws"
    printf '%s\n' '#!/bin/bash' 'echo "${CONFIG_JSON}"' > "${BATS_TEST_TMPDIR}/bin/jsonnet"
    for tool in ecschedule ecspresso; do
        printf '%s\n' '#!/bin/bash' 'exit 0' > "${BATS_TEST_TMPDIR}/bin/${tool}"
    done
    chmod +x "${BATS_TEST_TMPDIR}/bin/"*
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

run_script() {
    : > "${CALLS}"
    run bash "${AWS_SCRIPTS}/$1.sh" -p "${BATS_TEST_TMPDIR}/ecs/kind/app" "$2"
}

@test "deploy and apply set the retention even without other changes" {
    local call
    for call in "deploy_ecs_service deploy" "deploy_ecs_scheduled_task apply"; do
        run_script ${call}
        [ "${status}" -eq 0 ]
        [ "$(cat "${CALLS}")" = $'logs create-log-group --log-group-name /aws/ecs/x\nlogs put-retention-policy --log-group-name /aws/ecs/x --retention-in-days 14' ]
    done
}

@test "a config without log_retention_days leaves CloudWatch Logs untouched" {
    CONFIG_JSON='{"task":{}}'
    local call
    for call in "deploy_ecs_service deploy" "deploy_ecs_scheduled_task apply"; do
        run_script ${call}
        [ "${status}" -eq 0 ]
        [ ! -s "${CALLS}" ]
    done
}

@test "an existing log group still gets the retention" {
    CREATE_ERROR="An error occurred (ResourceAlreadyExistsException)"
    run_script deploy_ecs_service deploy
    [ "${status}" -eq 0 ]
    grep -q 'put-retention-policy' "${CALLS}"
}

@test "a CloudWatch Logs failure stops the deploy" {
    CREATE_ERROR="An error occurred (AccessDeniedException)"
    run_script deploy_ecs_service deploy
    [ "${status}" -ne 0 ]
    ! grep -q 'put-retention-policy' "${CALLS}"

    CREATE_ERROR="" PUT_STATUS=254
    run_script deploy_ecs_scheduled_task apply
    [ "${status}" -ne 0 ]
    [[ ${output} != *"Process completed successfully"* ]]
}
