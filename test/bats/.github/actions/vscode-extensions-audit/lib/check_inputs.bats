#!/usr/bin/env bats

# Tests for .github/actions/vscode-extensions-audit/lib/check_inputs.sh
#
# Use cases:
# - valid registry, severity and sha256 digest pass
# - an image tag, a digest one hex digit short and an uppercase digest are rejected
# - an unknown severity or registry is rejected
# - every rejected input is reported in one run
# - the default digest of action.yml passes the digest check

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_SCRIPT="$(bats_workspace_root)/.github/actions/vscode-extensions-audit/lib/check_inputs.sh"
ACTION_YML="$(bats_workspace_root)/.github/actions/vscode-extensions-audit/action.yml"

# run_check <registry> <severity> <digest>: run the script with the three inputs.
run_check() {
    run env REGISTRY="$1" SEVERITY="$2" VSIX_AUDIT_DIGEST="$3" bash "${TARGET_SCRIPT}"
}

@test "a digest one hex digit short or in uppercase is rejected" {
    run_check marketplace high "sha256:$(printf 'a%.0s' {1..63})"
    [ "${status}" -eq 1 ]
    run_check marketplace high "sha256:$(printf 'A%.0s' {1..64})"
    [ "${status}" -eq 1 ]
    run_check marketplace high "sha256:$(printf 'a%.0s' {1..64})"
    [ "${status}" -eq 0 ]
}

@test "an image tag instead of a digest is rejected" {
    run_check marketplace high "0.3.0"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"vsix_audit_digest must be sha256"* ]]
}

@test "an unknown severity is rejected" {
    run_check openvsx urgent "sha256:$(printf 'a%.0s' {1..64})"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"severity must be low, medium, high or critical: urgent"* ]]
}

@test "every rejected input is reported in one run" {
    run_check npm urgent "0.3.0"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"registry must be"* ]]
    [[ ${output} == *"severity must be"* ]]
    [[ ${output} == *"vsix_audit_digest must be sha256"* ]]
}

@test "the default digest of action.yml passes" {
    local digest
    digest="$(awk '/^  vsix_audit_digest:$/ { getline; gsub(/.*default: "|"$/, ""); print }' "${ACTION_YML}")"
    [[ ${digest} =~ ^sha256: ]]
    run_check marketplace critical "${digest}"
    [ "${status}" -eq 0 ]
}

@test "valid inputs pass" {
    run_check marketplace low "sha256:$(printf 'b%.0s' {1..64})"
    [ "${status}" -eq 0 ]
    run_check openvsx critical "sha256:$(printf 'b%.0s' {1..64})"
    [ "${status}" -eq 0 ]
}
