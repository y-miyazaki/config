#!/usr/bin/env bats

# Tests for the inline shell of .github/workflows/cd-aws-service-control-*.yaml
#
# Use cases:
# - a failed AWS call in discovery or control fails the step instead of reading as "no resource"
# - a resource that does not exist is skipped
# - ECS start replaces a discovered desired count of 0 with the default and keeps any other count; stop keeps the discovered count
# - a manual ECS service with a scalable target is controlled through its capacity, one without through its desired count
# - scheduled tasks take the cluster from the Arn of the ECS target, in discovery and in the manual scan

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/workflow.bash"

# setup: an aws stub that logs calls, fails the "<service> <command>" named by AWS_FAIL with AWS_ERROR,
# and otherwise prints the file named after the command (empty when there is none)
setup() {
    WORKFLOW_DIR="$(bats_workspace_root)/.github/workflows"
    export RUNNER_TEMP="${BATS_TEST_TMPDIR}" GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/output"
    export REPLY_DIR="${BATS_TEST_TMPDIR}/reply" CALLS="${BATS_TEST_TMPDIR}/calls"
    export AWS_FAIL="" AWS_ERROR="An error occurred (AccessDenied) when calling the operation"
    export ACTION=stop AUTO_DISCOVER=true DEFAULT_DESIRED_COUNT=2
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${REPLY_DIR}"
    : > "${CALLS}"
    cat > "${BATS_TEST_TMPDIR}/bin/aws" << 'STUB'
#!/bin/bash
echo "$*" >> "${CALLS}"
if [[ "$1 $2" == "${AWS_FAIL}" ]]; then
    echo "${AWS_ERROR}" >&2
    exit 254
fi
[[ ! -f "${REPLY_DIR}/$2" ]] || cat "${REPLY_DIR}/$2"
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/aws"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# run_step <workflow suffix> <step name>: run the step's shell with a fresh GITHUB_OUTPUT
run_step() {
    workflow_run_block "${WORKFLOW_DIR}/cd-aws-service-control-$1.yaml" "$2" > "${BATS_TEST_TMPDIR}/step.sh"
    : > "${GITHUB_OUTPUT}"
    run bash "${BATS_TEST_TMPDIR}/step.sh"
}

# discovered: decode the discovered items of the last step
discovered() {
    sed -n 's/^discovered_[a-z]*_b64=//p' "${GITHUB_OUTPUT}" | base64 -d | jq -c '[.[].item]'
}

# ecs_replies <desired count>: one cluster with one service without autoscaling
ecs_replies() {
    echo "arn:aws:ecs:r:1:cluster/prod" > "${REPLY_DIR}/list-clusters"
    echo "arn:aws:ecs:r:1:service/prod/web" > "${REPLY_DIR}/list-services"
    echo '[{"arn":"arn:aws:ecs:r:1:service/prod/web","desired":'"$1"'}]' > "${REPLY_DIR}/describe-services"
    echo '[]' > "${REPLY_DIR}/describe-scalable-targets"
}

# schedule_replies: one rule whose ECS target runs the task family batch on the cluster prod
schedule_replies() {
    echo '{"Rules":[{"Name":"nightly"}]}' > "${REPLY_DIR}/list-rules"
    echo '[{"Id":"1","Arn":"arn:aws:ecs:r:1:cluster/prod","RoleArn":"arn:aws:iam::1:role/r","EcsParameters":{"TaskDefinitionArn":"arn:aws:ecs:r:1:task-definition/batch:3"}}]' > "${REPLY_DIR}/list-targets-by-rule"
}

@test "a failed AWS call in discovery fails the step" {
    local case suffix step
    ecs_replies 1
    schedule_replies
    for case in \
        "batch|Discover Batch Job Queues|batch describe-job-queues" \
        "ec2|Discover EC2 Instances|ec2 describe-instances" \
        "ecs-scheduled-task|Discover ECS Scheduled Tasks|events list-rules" \
        "ecs-scheduled-task|Discover ECS Scheduled Tasks|events list-targets-by-rule" \
        "ecs-service|Discover ECS Services|application-autoscaling describe-scalable-targets" \
        "ecs-service|Discover ECS Services|ecs describe-services" \
        "ecs-service|Discover ECS Services|ecs list-clusters" \
        "ecs-service|Discover ECS Services|ecs list-services" \
        "rds-cluster|Discover RDS Clusters|rds describe-db-clusters" \
        "redshift|Discover Redshift Clusters|redshift describe-clusters"; do
        IFS='|' read -r suffix step AWS_FAIL <<< "${case}"
        run_step "${suffix}" "${step}"
        [ "${status}" -ne 0 ] || {
            echo "passed despite the error: ${case}"
            return 1
        }
        [[ ${output} == *AccessDenied* ]]
        [ ! -s "${GITHUB_OUTPUT}" ]
    done
}

@test "a failed AWS call in the control step fails the step" {
    local case suffix step
    export CLUSTER=prod SERVICE=web QUEUE_NAME=q INSTANCE_ID=i-1 TASK_DEFINITION=batch
    echo ACTIVE | tee "${REPLY_DIR}/describe-clusters" > "${REPLY_DIR}/describe-services"
    schedule_replies
    for case in \
        "batch|Control Batch Job Queue|batch describe-job-queues" \
        "ec2|Control EC2 Instance|ec2 describe-instances" \
        "ecs-scheduled-task|Control EventBridge Schedules|events list-rules" \
        "ecs-scheduled-task|Control EventBridge Schedules|events list-targets-by-rule" \
        "ecs-service|Control ECS Service|application-autoscaling describe-scalable-targets" \
        "ecs-service|Control ECS Service|ecs describe-clusters" \
        "ecs-service|Control ECS Service|ecs describe-services" \
        "rds-cluster|Control RDS Cluster|rds describe-db-clusters" \
        "redshift|Control Redshift Cluster|redshift describe-clusters"; do
        IFS='|' read -r suffix step AWS_FAIL <<< "${case}"
        run_step "${suffix}" "${step}"
        [ "${status}" -ne 0 ] || {
            echo "passed despite the error: ${case}"
            return 1
        }
        [[ ${output} == *AccessDenied* ]]
        [ ! -s "${GITHUB_OUTPUT}" ]
    done
}

@test "a manual ECS service is controlled through its scalable target when it has one" {
    local case target expected
    export CLUSTER=prod SERVICE=web
    echo ACTIVE | tee "${REPLY_DIR}/describe-clusters" > "${REPLY_DIR}/describe-services"
    # action, input min, input max, scalable target, expected call
    for case in \
        "start|2|6|1 4|--min-capacity 2 --max-capacity 6" \
        "start|0|0|3 4|--min-capacity 3 --max-capacity 4" \
        "start|0|0|0 0|--min-capacity 1 --max-capacity 1" \
        "stop|2|6|1 4|--min-capacity 0 --max-capacity 0" \
        "start|2|6|None|--desired-count 2" \
        "stop|2|6|None|--desired-count 0"; do
        IFS='|' read -r ACTION AUTOSCALING_MIN_CAPACITY AUTOSCALING_MAX_CAPACITY target expected <<< "${case}"
        export AUTOSCALING_MIN_CAPACITY AUTOSCALING_MAX_CAPACITY
        printf '%s\n' "${target/ /$'\t'}" > "${REPLY_DIR}/describe-scalable-targets"
        : > "${CALLS}"
        run_step ecs-service "Control ECS Service"
        [ "${status}" -eq 0 ]
        [ "$(grep -cE 'register-scalable-target|update-service' "${CALLS}")" -eq 1 ]
        grep -qE -- "(register-scalable-target|update-service).*${expected}\$" "${CALLS}"
    done
}

@test "a resource that does not exist is skipped" {
    local case suffix step code
    export CLUSTER=prod SERVICE=web QUEUE_NAME=q INSTANCE_ID=i-1
    for case in \
        "ec2|Control EC2 Instance|ec2 describe-instances|InvalidInstanceID.NotFound" \
        "rds-cluster|Control RDS Cluster|rds describe-db-clusters|DBClusterNotFoundFault" \
        "redshift|Control Redshift Cluster|redshift describe-clusters|ClusterNotFound"; do
        IFS='|' read -r suffix step AWS_FAIL code <<< "${case}"
        AWS_ERROR="An error occurred (${code}) when calling the operation: not found"
        run_step "${suffix}" "${step}"
        [ "${status}" -eq 0 ]
        grep -qx "skipped=true" "${GITHUB_OUTPUT}"
    done
    # ECS and Batch report a missing resource as an empty list: --output text prints None
    AWS_FAIL=""
    echo None | tee "${REPLY_DIR}/describe-clusters" > "${REPLY_DIR}/describe-job-queues"
    for case in "ecs-service|Control ECS Service" "batch|Control Batch Job Queue"; do
        run_step "${case%%|*}" "${case#*|}"
        [ "${status}" -eq 0 ]
        grep -qx "skipped=true" "${GITHUB_OUTPUT}"
    done
}

@test "discovery with no resource succeeds with an empty list" {
    echo '{"DBClusters":[]}' > "${REPLY_DIR}/describe-db-clusters"
    run_step rds-cluster "Discover RDS Clusters"
    [ "${status}" -eq 0 ]
    [ "$(discovered)" = "[]" ]
    run_step ecs-service "Discover ECS Services"
    [ "${status}" -eq 0 ]
    [ "$(discovered)" = "[]" ]
}

@test "ECS discovery replaces a desired count of 0 with the default on start only" {
    local case
    # action, discovered count, expected count
    for case in "start 0 2" "start 5 5" "stop 0 0" "stop 5 5"; do
        # shellcheck disable=SC2086
        set -- ${case}
        ACTION="$1"
        ecs_replies "$2"
        run_step ecs-service "Discover ECS Services"
        [ "${status}" -eq 0 ]
        [ "$(discovered | jq '.[0].desired_count')" = "$3" ]
    done
}

@test "the manual scan disables the rule of the given cluster and no other" {
    schedule_replies
    export CLUSTER=prod TASK_DEFINITION=batch
    run_step ecs-scheduled-task "Control EventBridge Schedules"
    [ "${status}" -eq 0 ]
    grep -qx "events disable-rule --name nightly" "${CALLS}"

    : > "${CALLS}"
    CLUSTER=other
    run_step ecs-scheduled-task "Control EventBridge Schedules"
    [ "${status}" -eq 0 ]
    [ "$(grep -c "disable-rule" "${CALLS}")" -eq 0 ]
}

@test "scheduled task discovery reads the cluster from the target Arn" {
    schedule_replies
    run_step ecs-scheduled-task "Discover ECS Scheduled Tasks"
    [ "${status}" -eq 0 ]
    [ "$(discovered)" = '[{"cluster":"prod","task_definition":"batch","rule_name":"nightly"}]' ]
}
