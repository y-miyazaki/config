#!/usr/bin/env bats

# Tests for .github/actions/aws-service-control-validate/lib/validate.sh
#
# Use cases:
# - rejects invalid action values
# - manual targets JSON is accepted when valid and rejected when not
# - auto_discover decodes base64 candidates and applies exclude/include patterns
# - candidates that are not a JSON array of {item, match, label} are rejected
# - non-array patterns (bare string, malformed JSON) fail closed; non-string elements are ignored; empty arrays are allowed
# - empty targets emit targets=[] without failure

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

VALIDATE_LIB="$(bats_workspace_root)/.github/actions/aws-service-control-validate/lib/validate.sh"

setup() {
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github_output"
    : > "${GITHUB_OUTPUT}"
    export ACTION="start"
    export AUTO_DISCOVER="false"
    export DISCOVERED_B64=""
    export INPUT_FIELD_NAME="instances"
    export MANUAL_TARGETS_JSON='["i-123"]'
    export RESOURCE_LABEL="EC2 instances"
}

# run_discovered <candidates-json> [exclude-json] [include-json]: run the validator in auto-discover mode
run_discovered() {
    local b64
    b64=$(printf '%s' "$1" | base64 -w0)
    run env ACTION=start AUTO_DISCOVER=true DISCOVERED_B64="${b64}" EXCLUDE_PATTERNS="${2:-[]}" INCLUDE_PATTERNS="${3:-[]}" \
        MANUAL_TARGETS_JSON="[]" INPUT_FIELD_NAME=job_queues RESOURCE_LABEL="Batch job queues" GITHUB_OUTPUT="${GITHUB_OUTPUT}" \
        bash "${VALIDATE_LIB}"
}

CANDIDATES='[{"item":"queue-a","match":["queue-a"],"label":"queue-a"},{"item":"queue-b-dev","match":["queue-b-dev"],"label":"queue-b-dev"}]'

@test "auto-discover drops candidates matching an exclude pattern" {
    run_discovered "${CANDIDATES}" '["-dev"]'
    [ "$status" -eq 0 ]
    [[ $output == *"Excluding: queue-b-dev [matched exclude pattern: \"-dev\"]"* ]]
    grep -q '^\["queue-a"\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover exclude wins over include" {
    run_discovered "${CANDIDATES}" '["queue-b"]' '["queue-b"]'
    [ "$status" -eq 0 ]
    grep -q '^\[\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover excludes on a later match entry" {
    run_discovered '[{"item":"i-1","match":["i-1","web-name"],"label":"i-1"}]' '["web-name"]'
    [ "$status" -eq 0 ]
    grep -q '^\[\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover ignores empty-string patterns" {
    run_discovered "${CANDIDATES}" '[""]' '[""]'
    [ "$status" -eq 0 ]
    grep -q '^\["queue-a","queue-b-dev"\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover accepts empty pattern arrays" {
    run_discovered "${CANDIDATES}" '[]' '[]'
    [ "$status" -eq 0 ]
    grep -q '^\["queue-a","queue-b-dev"\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover ignores non-string pattern elements" {
    run_discovered "${CANDIDATES}" '["-dev", 5, null]'
    [ "$status" -eq 0 ]
    grep -q '^\["queue-a"\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover keeps every candidate item without patterns" {
    run_discovered "${CANDIDATES}"
    [ "$status" -eq 0 ]
    grep -q '^\["queue-a","queue-b-dev"\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover keeps only candidates matching an include pattern" {
    run_discovered "${CANDIDATES}" '[]' '["queue-b"]'
    [ "$status" -eq 0 ]
    [[ $output == *"Skipping: queue-a [no include pattern matched]"* ]]
    grep -q '^\["queue-b-dev"\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover matches any string in match and keeps object items" {
    run_discovered '[{"item":{"cluster":"c1"},"match":["c1","svc-web"],"label":"c1/svc-web"}]' '[]' '["web"]'
    [ "$status" -eq 0 ]
    grep -q '^\[{"cluster":"c1"}\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover rejects candidates that are not {item, match, label} objects" {
    run_discovered '["queue-a"]'
    [ "$status" -eq 1 ]
    [[ $output == *"not a JSON array of {item, match, label}"* ]]
}

@test "auto-discover rejects candidates whose match is not an array of strings" {
    run_discovered '[{"item":"a","match":[null],"label":"a"}]' '["x"]'
    [ "$status" -eq 1 ]
    [[ $output == *"not a JSON array of {item, match, label}"* ]]
}

@test "auto-discover rejects invalid candidates JSON" {
    run_discovered 'not-json'
    [ "$status" -eq 1 ]
}

@test "auto-discover treats whitespace-only empty include list as no filter" {
    run_discovered "${CANDIDATES}" '[ ]' '[
]'
    [ "$status" -eq 0 ]
    grep -q '^\["queue-a","queue-b-dev"\]$' "${GITHUB_OUTPUT}"
}

@test "auto-discover rejects a bare-string exclude pattern" {
    run_discovered "${CANDIDATES}" 'queue-a'
    [ "$status" -eq 1 ]
    [[ $output == *"exclude_patterns is not a JSON array"* ]]
    run grep -q "^targets=" "${GITHUB_OUTPUT}"
    [ "$status" -ne 0 ]
}

@test "auto-discover rejects an include pattern that is not an array" {
    run_discovered "${CANDIDATES}" '[]' '"queue-a"'
    [ "$status" -eq 1 ]
    [[ $output == *"include_patterns is not a JSON array"* ]]
}

@test "auto-discover rejects malformed exclude JSON" {
    run_discovered "${CANDIDATES}" 'not-json'
    [ "$status" -eq 1 ]
    [[ $output == *"exclude_patterns is not a JSON array"* ]]
}

@test "auto-discover with empty discovered_b64 fails closed" {
    run env ACTION=start AUTO_DISCOVER=true DISCOVERED_B64="" MANUAL_TARGETS_JSON="[]" INPUT_FIELD_NAME=x RESOURCE_LABEL=x GITHUB_OUTPUT="${GITHUB_OUTPUT}" bash "${VALIDATE_LIB}"
    [ "$status" -eq 1 ]
    [[ $output == *"discovered_b64 is empty"* ]]
    run grep -q '^targets' "${GITHUB_OUTPUT}"
    [ "$status" -ne 0 ]
}

@test "auto-discover with an empty candidate list yields empty targets" {
    run_discovered '[]'
    [ "$status" -eq 0 ]
    grep -q '^\[\]$' "${GITHUB_OUTPUT}"
}

@test "check_service_control_inputs accepts manual targets json" {
    # shellcheck disable=SC1090
    source "${VALIDATE_LIB}"
    run bash -c 'source "'"${VALIDATE_LIB}"'"; ACTION=start AUTO_DISCOVER=false MANUAL_TARGETS_JSON="[\"i-123\"]" INPUT_FIELD_NAME=instances RESOURCE_LABEL="EC2 instances" GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" check_service_control_inputs'
    [ "$status" -eq 0 ]
    grep -q '^targets<<TARGETS_EOF$' "${GITHUB_OUTPUT}"
    grep -q '^\["i-123"\]$' "${GITHUB_OUTPUT}"
}

@test "check_service_control_inputs emits empty targets array" {
    # shellcheck disable=SC1090
    source "${VALIDATE_LIB}"
    run bash -c 'source "'"${VALIDATE_LIB}"'"; ACTION=start AUTO_DISCOVER=false MANUAL_TARGETS_JSON="[]" INPUT_FIELD_NAME=instances RESOURCE_LABEL="EC2 instances" GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" check_service_control_inputs'
    [ "$status" -eq 0 ]
    grep -q '^targets<<TARGETS_EOF$' "${GITHUB_OUTPUT}"
    grep -q '^\[\]$' "${GITHUB_OUTPUT}"
}

@test "check_service_control_inputs rejects invalid action" {
    # shellcheck disable=SC1090
    source "${VALIDATE_LIB}"
    run bash -c 'source "'"${VALIDATE_LIB}"'"; ACTION=pause AUTO_DISCOVER=false MANUAL_TARGETS_JSON="[]" INPUT_FIELD_NAME=instances RESOURCE_LABEL="EC2 instances" GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" check_service_control_inputs'
    [ "$status" -eq 1 ]
    [[ $output == *"action must be 'start' or 'stop'"* ]]
}

@test "check_service_control_inputs rejects invalid manual targets json" {
    # shellcheck disable=SC1090
    source "${VALIDATE_LIB}"
    run bash -c 'source "'"${VALIDATE_LIB}"'"; ACTION=start AUTO_DISCOVER=false MANUAL_TARGETS_JSON="not-json" INPUT_FIELD_NAME=instances RESOURCE_LABEL="EC2 instances" GITHUB_OUTPUT="'"${GITHUB_OUTPUT}"'" check_service_control_inputs'
    [ "$status" -eq 1 ]
    [[ $output == *"is not valid JSON"* ]]
}

@test "check_service_control_inputs rejects manual targets that are not a JSON array" {
    run env AUTO_DISCOVER=false MANUAL_TARGETS_JSON='{"a":"i-1"}' GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/out" \
        bash -c "source '${VALIDATE_LIB}'; INPUT_FIELD_NAME=ids RESOURCE_LABEL=ids ACTION=stop; check_service_control_inputs"
    [ "$status" -ne 0 ]
    [[ $output == *"is not a JSON array"* ]]
}
