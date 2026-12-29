#!/usr/bin/env bats
# shellcheck disable=SC2016 # mock bodies expand when the mock runs

# Tests for the inline shell of .github/workflows/cd-aws-ecs.yaml, ci-aws-ecs.yaml, cd-github-pages-multi.yaml, cd-aws-resources.yaml, cd-aws-batch-schedules.yaml, cd-aws-service-control.yaml and cd-aws-service-control-ecs-service.yaml
#
# Use cases:
# - ecschedule runs with -prune when the config has a trackingId or is the only scheduled task directory
# - ecschedule runs without -prune, with a warning, when several directories share the default trackingId
# - a single configured Pages artifact is downloaded by name, several without a name
# - a configured Pages artifact that is missing from the run fails the merge
# - the AWS report artifact steps move the output, warn on an empty output directory, and fail when the move fails
# - the service control summary reports failure before cancelled, and cancelled before success
# - the maxCapacity warning of the ECS service control shows the value it replaces

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/workflow.bash"

setup() {
    WORKFLOW_DIR="$(bats_workspace_root)/.github/workflows"
    export CALLS="${BATS_TEST_TMPDIR}/calls" BATCH_PATH="${BATS_TEST_TMPDIR}/task" CONFIG_JSON=""
    export AWS_REGION=r ENVIRONMENT=dev MATRIX_NAME=batch ECSCHEDULE_CONFIG=e.jsonnet ECSPRESSO_CONFIG=s.jsonnet
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATCH_PATH}"
    printf '%s\n' '#!/bin/bash' 'echo 123456789012' > "${BATS_TEST_TMPDIR}/bin/aws"
    printf '%s\n' '#!/bin/bash' 'echo "${CONFIG_JSON}"' > "${BATS_TEST_TMPDIR}/bin/jsonnet"
    printf '%s\n' '#!/bin/bash' 'exit 0' > "${BATS_TEST_TMPDIR}/bin/ecspresso"
    # diff prints a change so the deploy step goes on to apply
    printf '%s\n' '#!/bin/bash' 'echo "${*:3}" >> "${CALLS}"' 'echo "+changed"' > "${BATS_TEST_TMPDIR}/bin/ecschedule"
    chmod +x "${BATS_TEST_TMPDIR}/bin/"*
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# run_ecschedule <config JSON> <directory count>: run the CI and the CD step, collecting the ecschedule arguments in CALLS
run_ecschedule() {
    export CONFIG_JSON="$1" SCHEDULED_TASK_DIR_COUNT="$2"
    : > "${CALLS}"
    workflow_run_block "${WORKFLOW_DIR}/ci-aws-ecs.yaml" "Verify Scheduled Task" > "${BATS_TEST_TMPDIR}/ci.sh"
    workflow_run_block "${WORKFLOW_DIR}/cd-aws-ecs.yaml" "Deploy Scheduled Task" > "${BATS_TEST_TMPDIR}/cd.sh"
    run bash -c 'bash "$1/ci.sh" && bash "$1/cd.sh"' _ "${BATS_TEST_TMPDIR}"
}

@test "a missing Pages artifact fails the merge" {
    workflow_run_block "${WORKFLOW_DIR}/cd-github-pages-multi.yaml" "Merge artifacts" \
        | sed "s#/tmp/#${BATS_TEST_TMPDIR}/#g" > "${BATS_TEST_TMPDIR}/merge.sh"
    mkdir -p "${BATS_TEST_TMPDIR}/all-artifacts/a"
    echo hi > "${BATS_TEST_TMPDIR}/all-artifacts/a/index.html"
    echo '{"name":"a","display_name":"A"}' > "${BATS_TEST_TMPDIR}/artifacts.jsonl"
    run bash -c 'cd "$1" && bash merge.sh' _ "${BATS_TEST_TMPDIR}"
    [ "${status}" -eq 0 ]
    [ -f "${BATS_TEST_TMPDIR}/merged-pages/a/index.html" ]

    echo '{"name":"b","display_name":"B"}' >> "${BATS_TEST_TMPDIR}/artifacts.jsonl"
    run bash -c 'cd "$1" && bash merge.sh' _ "${BATS_TEST_TMPDIR}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"Artifact not found in this run: b"* ]]
}

@test "a single Pages artifact is named for the download, several are not" {
    workflow_run_block "${WORKFLOW_DIR}/cd-github-pages-multi.yaml" "Validate artifacts configuration" \
        | sed "s#/tmp/#${BATS_TEST_TMPDIR}/#g" > "${BATS_TEST_TMPDIR}/validate.sh"
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/out"
    export ARTIFACTS='[{"name":"a","display_name":"A"}]'
    : > "${GITHUB_OUTPUT}"
    jq -c '.[]' <<< "${ARTIFACTS}" > "${BATS_TEST_TMPDIR}/artifacts.jsonl"
    run bash "${BATS_TEST_TMPDIR}/validate.sh"
    [ "${status}" -eq 0 ]
    [ "$(cat "${GITHUB_OUTPUT}")" = "single_name=a" ]

    ARTIFACTS='[{"name":"a","display_name":"A"},{"name":"b","display_name":"B"}]'
    : > "${GITHUB_OUTPUT}"
    jq -c '.[]' <<< "${ARTIFACTS}" > "${BATS_TEST_TMPDIR}/artifacts.jsonl"
    run bash "${BATS_TEST_TMPDIR}/validate.sh"
    [ "${status}" -eq 0 ]
    [ ! -s "${GITHUB_OUTPUT}" ]
}

@test "an ECS maxCapacity below minCapacity is reported with its old value" {
    workflow_run_block "${WORKFLOW_DIR}/cd-aws-service-control-ecs-service.yaml" "Control ECS Service" \
        | awk '/# Ensure max is at least equal to min/ { f = 1 } f { print } f && /^ *fi$/ { exit }' > "${BATS_TEST_TMPDIR}/clamp.sh"
    [ -s "${BATS_TEST_TMPDIR}/clamp.sh" ]
    run env RESTORE_MIN=3 RESTORE_MAX=1 bash -c 'source "$1"; echo "max=${RESTORE_MAX}"' _ "${BATS_TEST_TMPDIR}/clamp.sh"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"maxCapacity (1) was less than minCapacity (3)"* ]]
    [[ ${output} == *"max=3"* ]]
}

@test "artifact steps move the output, warn when it is empty and fail when the move fails" {
    local workflow dir step
    for workflow in cd-aws-resources cd-aws-batch-schedules; do
        dir="${BATS_TEST_TMPDIR}/${workflow}"
        mkdir -p "${dir}/out"
        step="$(grep -m1 -oE 'Prepare artifact.*' "${WORKFLOW_DIR}/${workflow}.yaml")"
        workflow_run_block "${WORKFLOW_DIR}/${workflow}.yaml" "${step}" > "${dir}/step.sh"
        [ -s "${dir}/step.sh" ]

        run env OUTDIR=out ARTIFACT_BASE=base bash -c 'cd "$1" && bash step.sh' _ "${dir}"
        [ "${status}" -eq 0 ]
        [[ ${output} == *"::warning::No files in out"* ]]

        echo x > "${dir}/out/a.csv"
        run env OUTDIR=out ARTIFACT_BASE=base bash -c 'cd "$1" && bash step.sh' _ "${dir}"
        [ "${status}" -eq 0 ]
        [ -f "${dir}/artifact-output/base/a.csv" ]

        # A directory cannot replace the file that is already there
        mkdir "${dir}/out/a.csv"
        run env OUTDIR=out ARTIFACT_BASE=base bash -c 'cd "$1" && bash step.sh' _ "${dir}"
        [ "${status}" -ne 0 ]
    done
}

@test "ecschedule keeps -prune with a trackingId or a single directory" {
    local args
    for args in '{"trackingId":"batch"}|2' '{"cluster":"prod"}|1'; do
        run_ecschedule "${args%|*}" "${args##*|}"
        [ "${status}" -eq 0 ]
        [ "$(cat "${CALLS}")" = $'diff -all -prune -u\ndiff -all -prune -u\napply -all -prune' ]
        [[ ${output} != *"::warning::"* ]]
    done
}

@test "ecschedule skips -prune when several directories have no trackingId" {
    run_ecschedule '{"cluster":"prod"}' 2
    [ "${status}" -eq 0 ]
    [ "$(cat "${CALLS}")" = $'diff -all -u\ndiff -all -u\napply -all' ]
    [[ ${output} == *"::warning::batch: the ecschedule config has no trackingId"* ]]
}

@test "service control summary ranks failure, then cancelled, then success" {
    workflow_run_block "${WORKFLOW_DIR}/cd-aws-service-control.yaml" "Prepare summary data" \
        | awk '/# Determine overall status/ { f = 1 } f { print }' > "${BATS_TEST_TMPDIR}/status.sh"
    [ -s "${BATS_TEST_TMPDIR}/status.sh" ]
    local case_
    for case_ in 'failure cancelled failure' 'success cancelled cancelled' 'success skipped success' 'skipped skipped skipped'; do
        read -r ec2 ecs expected <<< "${case_}"
        export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/out"
        : > "${GITHUB_OUTPUT}"
        run env EC2_RESULT="${ec2}" ECS_RESULT="${ecs}" BATCH_RESULT=skipped ECS_SCHEDULED_TASK_RESULT=skipped \
            RDS_RESULT=skipped REDSHIFT_RESULT=skipped bash "${BATS_TEST_TMPDIR}/status.sh"
        [ "${status}" -eq 0 ]
        grep -qx "overall_status=${expected}" "${GITHUB_OUTPUT}"
    done
}
