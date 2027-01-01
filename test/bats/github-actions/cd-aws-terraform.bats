#!/usr/bin/env bats

# Tests for the inline shell of .github/workflows/cd-aws-terraform.yaml
#
# Use cases:
# - the protected resource check stops on a deletion or replacement of a listed type and prints only its address
# - types may be separated by any whitespace; a list with no type is refused
# - updates, creations, unlisted types and a plan without changes pass the check
# - the check refuses to run without plan=true and when the plan cannot be read
# - the failure notification posts to the channel with the token of the secret, and fails when Slack answers ok=false

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/workflow.bash"

# setup: stubs for terraform (prints PLAN_JSON or fails), aws (prints the secret) and curl (logs its input, prints SLACK_REPLY)
setup() {
    WORKFLOW="$(bats_workspace_root)/.github/workflows/cd-aws-terraform.yaml"
    export RUNNER_TEMP="${BATS_TEST_TMPDIR}" TERRAFORM_PATH=tf PLAN=true
    export COMPONENT=monitor ENVIRONMENT=prd GITHUB_REPOSITORY=org/repo RUN_URL=https://example.test/run/1
    export PROTECTED_RESOURCE_TYPES="aws_s3_bucket aws_kms_key" PLAN_JSON='{}' TERRAFORM_EXIT=0
    export SLACK_CHANNEL_ID=C123 SLACK_SECRET_ID=base/slack/monitor SLACK_REPLY='{"ok":true}'
    export CURL_LOG="${BATS_TEST_TMPDIR}/curl.log"
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    # shellcheck disable=SC2016
    {
        printf '#!/bin/bash\nprintf "%%s" "${PLAN_JSON}"\nexit "${TERRAFORM_EXIT}"\n' > "${BATS_TEST_TMPDIR}/bin/terraform"
        printf '#!/bin/bash\necho "{\\"oauth_access_token\\":\\"dummy-token\\"}"\n' > "${BATS_TEST_TMPDIR}/bin/aws"
        printf '#!/bin/bash\n{ echo "args: $*"; cat; } > "${CURL_LOG}"\necho "${SLACK_REPLY}"\n' > "${BATS_TEST_TMPDIR}/bin/curl"
    }
    chmod +x "${BATS_TEST_TMPDIR}/bin/"*
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# change <type> <actions JSON>: set the plan to one resource change
change() {
    PLAN_JSON='{"resource_changes":[{"address":"module.x.'"$1"'.this","type":"'"$1"'","change":{"actions":'"$2"',"before":{"v":"hidden-value"}}}]}'
}

# run_step <step name>: run the step's shell
run_step() {
    workflow_run_block "${WORKFLOW}" "$1" > "${BATS_TEST_TMPDIR}/step.sh"
    run bash "${BATS_TEST_TMPDIR}/step.sh"
}

@test "a deletion or replacement of a protected type stops the apply" {
    local actions
    for actions in '["delete"]' '["delete","create"]' '["create","delete"]'; do
        change aws_kms_key "${actions}"
        run_step "Check protected resources"
        [ "${status}" -eq 1 ]
        [[ ${output} == *"module.x.aws_kms_key.this"* ]]
        [[ ${output} != *"hidden-value"* ]]
    done
}

@test "a plan that cannot be read stops the apply" {
    TERRAFORM_EXIT=1
    run_step "Check protected resources"
    [ "${status}" -ne 0 ]
}

@test "a list without any type is refused" {
    PROTECTED_RESOURCE_TYPES=$' \n'
    run_step "Check protected resources"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"holds no resource type"* ]]
}

@test "newline-separated types are protected" {
    PROTECTED_RESOURCE_TYPES=$'aws_s3_bucket\naws_kms_key\n'
    change aws_kms_key '["delete"]'
    run_step "Check protected resources"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"module.x.aws_kms_key.this"* ]]
}

@test "other changes pass the check" {
    run_step "Check protected resources"
    [ "${status}" -eq 0 ]
    change aws_s3_bucket '["update"]'
    run_step "Check protected resources"
    [ "${status}" -eq 0 ]
    change aws_s3_bucket '["create"]'
    run_step "Check protected resources"
    [ "${status}" -eq 0 ]
    change aws_s3_bucket_policy '["delete"]'
    run_step "Check protected resources"
    [ "${status}" -eq 0 ]
}

@test "the check refuses to run without a plan" {
    PLAN=false
    run_step "Check protected resources"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"requires plan=true"* ]]
}

@test "the failure is posted to the channel without the token in the arguments" {
    run_step "Notify Slack of failure"
    [ "${status}" -eq 0 ]
    grep -q '"channel": "C123"' "${CURL_LOG}"
    grep -q 'org/repo monitor prd <https://example.test/run/1|Open the run>' "${CURL_LOG}"
    run grep -q dummy-token "${CURL_LOG}"
    [ "${status}" -ne 0 ]
}

@test "the notification fails when Slack answers ok=false" {
    SLACK_REPLY='{"ok":false,"error":"not_in_channel"}'
    run_step "Notify Slack of failure"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"not_in_channel"* ]]
}
