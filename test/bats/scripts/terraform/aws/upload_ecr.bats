#!/usr/bin/env bats

# Tests for scripts/terraform/aws/upload_ecr.sh
#
# Use cases:
# - authenticate_ecr prints the registry URL in dry-run mode without calling aws or docker
# - build_docker_image keeps docker build output off stdout, which carries only the image name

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

@test "build_docker_image prints only the image name on stdout" {
    touch "${BATS_TEST_TMPDIR}/Dockerfile"
    # shellcheck disable=SC2016 # expanded by the inner shell
    run bash -c 'source "$1"
        docker() { echo "Step 1/1 : FROM scratch"; }
        DRY_RUN=false VERBOSE=false DOCKER_PLATFORM=linux/arm64 DOCKERFILE_PATH="$2/Dockerfile" BUILD_CONTEXT="$2" IMAGE_TAG=latest
        build_docker_image repo registry.example 2> /dev/null' _ "$(bats_workspace_root)/scripts/terraform/aws/upload_ecr.sh" "${BATS_TEST_TMPDIR}"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 1 ]
    [[ $output == registry.example/repo:* ]]
}
