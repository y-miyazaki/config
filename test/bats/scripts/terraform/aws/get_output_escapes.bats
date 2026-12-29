#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/terraform/aws/get_sqs_dlq_info.sh and get_ecs_container_sights.sh
#
# Use cases:
# - generate_terraform_output emits one block per item with values copied verbatim
# - values containing backslashes are not interpreted as escape sequences

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TERRAFORM_DIR="$(bats_workspace_root)/scripts/terraform/aws"

@test "generate_terraform_output emits one block per item with values copied verbatim" {
    run bash -c "source '${TERRAFORM_DIR}/get_sqs_dlq_info.sh'; out=\$(generate_terraform_output q1 q-2 2>/dev/null); output_result \"\$out\" 2>/dev/null"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "[" ]
    [ "${lines[1]}" = "  {" ]
    [ "${lines[2]}" = '    QueueName = "q1"' ]
    [ "${lines[3]}" = "  }," ]
    [ "${lines[5]}" = '    QueueName = "q-2"' ]
    [ "${lines[6]}" = "  }" ]
    [ "${lines[7]}" = "]" ]
}

@test "values containing backslashes are not interpreted as escape sequences" {
    run bash -c "source '${TERRAFORM_DIR}/get_ecs_container_sights.sh'; out=\$(generate_terraform_output 'a\\nb' 2>/dev/null); output_result \"\$out\" 2>/dev/null"
    [ "$status" -eq 0 ]
    [[ $output == *'TaskDefinitionFamily = "a\nb"'* ]]
    [ "${#lines[@]}" -eq 6 ]
}

@test "no results produce no phantom empty item" {
    run bash -c "source '${TERRAFORM_DIR}/get_ecs_container_sights.sh'; readarray -t a < <(extract_unique_families '' 2>/dev/null); echo \"\${#a[@]}\""
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "0" ]

    run bash -c "source '${TERRAFORM_DIR}/get_sqs_dlq_info.sh'; readarray -t a < <(process_dlq_information '' 2>/dev/null); echo \"\${#a[@]}\""
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = "0" ]
}
