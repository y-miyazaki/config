#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/terraform/aws/get_vpc_info.sh
#
# Use cases:
# - report_vpc_resources reports found and not-found results
# - report_vpc_resources stops when the AWS query fails instead of reporting "not found"
# - check_vpc_peering queries the VPC as requester and as accepter

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

VPC_SCRIPT="$(bats_workspace_root)/scripts/terraform/aws/get_vpc_info.sh"

@test "report_vpc_resources reports found and not-found results" {
    run bash -c "source '${VPC_SCRIPT}' && VERBOSE=true report_vpc_resources InstanceId found none echo InstanceId: i-1"
    [ "$status" -eq 0 ]
    [[ $output == *"InstanceId: i-1"* && $output == *"found"* ]]

    run bash -c "source '${VPC_SCRIPT}' && VERBOSE=true report_vpc_resources InstanceId found none echo '{}'"
    [ "$status" -eq 0 ]
    [[ $output == *"none"* ]]
}

@test "report_vpc_resources stops when the query fails" {
    run bash -c "source '${VPC_SCRIPT}' && report_vpc_resources InstanceId found none false"
    [ "$status" -ne 0 ]
    [[ $output == *"AWS query failed"* ]]
    [[ $output != *"none"* ]]
}

@test "check_vpc_peering queries both sides of a connection" {
    run bash -c "source '${VPC_SCRIPT}' && aws() { echo \"\$*\" >&2; } && AWS_REGION=r VPC_ID=vpc-1 check_vpc_peering"
    [ "$status" -eq 0 ]
    [[ $output == *"requester-vpc-info.vpc-id,Values=vpc-1"* ]]
    [[ $output == *"accepter-vpc-info.vpc-id,Values=vpc-1"* ]]
}
