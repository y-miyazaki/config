#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/terraform/aws/init_sops_kms.sh
#
# Use cases:
# - creates the key, alias and rotation when the alias does not exist and prints the key ARN
# - reuses an existing alias, re-applies the key policy to the resolved key ID and does not create a second key
# - refuses to reuse a key that is not enabled, not symmetric or not tagged Purpose=sops
# - dry-run prints the key policy and makes no change call
# - builds the key policy: root statement of the caller account (alone when no role option is given),
#   admin without use of the key, Encrypt only for editors, decrypt-only roles, repeated roles,
#   no editor statement without editors
# - stops without creating a key when the lookup fails for a reason other than NotFoundException
# - reports the key ID when create-alias fails after create-key; fails on create-key, put-key-policy and sts errors
# - rejects a missing or malformed alias, a malformed role ARN, a role from another account, a missing option value, an unknown option
# - uses AWS_REGION when --region is not given, prints help, and reports a missing aws CLI with a system-only PATH

bats_require_minimum_version 1.5.0

TARGET_SCRIPT="${BATS_TEST_DIRNAME}/../../../../../scripts/terraform/aws/init_sops_kms.sh"
ADMIN_ARN="arn:aws:iam::123456789012:role/admin"
EDITOR_ARN="arn:aws:iam::123456789012:role/developer"
DECRYPT_ARN="arn:aws:iam::123456789012:role/ci"
KEY_ID="11111111-2222-3333-4444-555555555555"
KEY_ARN="arn:aws:kms:ap-northeast-1:123456789012:key/${KEY_ID}"

setup() {
    STUB_DIR="${BATS_TEST_TMPDIR}/bin"
    AWS_LOG="${BATS_TEST_TMPDIR}/aws.log"
    mkdir -p "${STUB_DIR}"
    : > "${AWS_LOG}"
    export AWS_LOG KEY_ARN
    export AWS_STUB_EXISTS=false
    export AWS_STUB_FAIL_CALL=""
    export AWS_STUB_FAIL_ID_ONLY=false
    export AWS_STUB_FAIL_QUERY=""
    export AWS_STUB_PURPOSE=sops
    export AWS_STUB_SPEC=SYMMETRIC_DEFAULT
    export AWS_STUB_STATE=Enabled

    # Records every call. AWS_STUB_EXISTS, AWS_STUB_STATE, AWS_STUB_SPEC and AWS_STUB_PURPOSE describe the
    # existing key; AWS_STUB_FAIL_CALL ("<service> <operation>") makes that call fail with AccessDeniedException,
    # narrowed by AWS_STUB_FAIL_QUERY (substring of --query) and AWS_STUB_FAIL_ID_ONLY (only a key ID, not an alias).
    cat > "${STUB_DIR}/aws" << 'EOF'
#!/bin/bash
echo "$*" >> "${AWS_LOG}"
key_id=""
query=""
for ((i = 1; i < $#; i++)); do
    j=$((i + 1))
    case "${!i}" in
        --key-id) key_id="${!j}" ;;
        --query) query="${!j}" ;;
    esac
done
fail=false
[[ -n ${AWS_STUB_FAIL_CALL} && "$1 $2" == "${AWS_STUB_FAIL_CALL}" ]] && fail=true
[[ ${fail} == true && -n ${AWS_STUB_FAIL_QUERY} && ${query} != *"${AWS_STUB_FAIL_QUERY}"* ]] && fail=false
[[ ${fail} == true && ${AWS_STUB_FAIL_ID_ONLY} == true && ${key_id} == alias/* ]] && fail=false
if [[ ${fail} == true ]]; then
    echo "An error occurred (AccessDeniedException) when calling the $2 operation" >&2
    exit 255
fi
case "$1 $2" in
    "sts get-caller-identity")
        echo "123456789012"
        ;;
    "kms describe-key")
        if [[ ${query} == *KeyState* ]]; then
            printf '%s\t%s\n' "${AWS_STUB_STATE}" "${AWS_STUB_SPEC}"
        elif [[ ${key_id} == alias/* && ${AWS_STUB_EXISTS} != "true" ]]; then
            echo "An error occurred (NotFoundException) when calling the DescribeKey operation" >&2
            exit 255
        else
            echo "${KEY_ARN}"
        fi
        ;;
    "kms create-key")
        echo "11111111-2222-3333-4444-555555555555"
        ;;
    "kms list-resource-tags")
        echo "${AWS_STUB_PURPOSE}"
        ;;
esac
exit 0
EOF
    chmod +x "${STUB_DIR}/aws"
    export PATH="${STUB_DIR}:${PATH}"
}

teardown() {
    rm -rf "${STUB_DIR}" "${AWS_LOG}"
}

# Runs a dry-run and leaves the policy JSON in $output (stderr is separated).
dry_run_policy() {
    run --separate-stderr bash "${TARGET_SCRIPT}" --dry-run --region ap-northeast-1 "$@"
    [ "$status" -eq 0 ]
}

@test "admin statement excludes encrypt, decrypt, PutKeyPolicy and CreateGrant" {
    dry_run_policy --alias example-sops --admin-role-arn "${ADMIN_ARN}" --editor-role-arn "${EDITOR_ARN}"
    run jq -e '.Statement[] | select(.Sid == "AllowKeyAdministration")
        | (.Principal.AWS == ["arn:aws:iam::123456789012:role/admin"])
        and ([.Action[] | select(test("Encrypt|Decrypt|ReEncrypt|PutKeyPolicy|CreateGrant|GenerateDataKey|[*]"))] | length == 0)
        and (.Action | index("kms:EnableKeyRotation")) != null' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "builds a root-only policy without any role option and creates the key" {
    dry_run_policy --alias example-sops
    run jq -e '(.Statement | length == 1) and (.Statement[0].Sid == "EnableIamPolicies")' <<< "${output}"
    [ "$status" -eq 0 ]
    run --separate-stderr bash "${TARGET_SCRIPT}" --alias example-sops --region ap-northeast-1
    [ "$status" -eq 0 ]
    [ "$output" = "${KEY_ARN}" ]
    grep -q "kms create-key" "${AWS_LOG}"
}

@test "builds a decrypt-only policy without admin and editor roles" {
    dry_run_policy --alias example-sops --decrypt-role-arn "${DECRYPT_ARN}"
    run jq -e '([.Statement[].Sid] == ["EnableIamPolicies", "AllowSopsDecrypt"])' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "creates the key, alias and rotation and prints the key ARN" {
    run --separate-stderr bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -eq 0 ]
    [ "$output" = "${KEY_ARN}" ]
    grep -q "kms create-key" "${AWS_LOG}"
    grep -q "kms create-alias .*--alias-name alias/example-sops --target-key-id ${KEY_ID}" "${AWS_LOG}"
    grep -q "kms enable-key-rotation .*--key-id ${KEY_ID}" "${AWS_LOG}"
}

@test "dry-run prints the key policy and makes no change call" {
    dry_run_policy --alias example-sops --admin-role-arn "${ADMIN_ARN}" --editor-role-arn "${EDITOR_ARN}"
    [[ $output == *"AllowKeyAdministration"* ]]
    run ! grep -q -E "create-key|create-alias|put-key-policy|enable-key-rotation" "${AWS_LOG}"
}

@test "editor roles get Encrypt and decrypt-only roles do not" {
    dry_run_policy --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --decrypt-role-arn "${DECRYPT_ARN}"
    run jq -e --arg editor "${EDITOR_ARN}" --arg ci "${DECRYPT_ARN}" \
        '(.Statement[] | select(.Sid == "AllowSopsEdit") | (.Principal.AWS == [$editor]) and ((.Action | index("kms:Encrypt")) != null) and ((.Action | index("kms:Decrypt")) != null))
        and (.Statement[] | select(.Sid == "AllowSopsDecrypt") | (.Principal.AWS == [$ci]) and ((.Action | index("kms:Encrypt")) == null) and ((.Action | index("kms:Decrypt")) != null))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "editor statement is absent without an editor role" {
    dry_run_policy --alias example-sops --admin-role-arn "${ADMIN_ARN}" --decrypt-role-arn "${DECRYPT_ARN}"
    run jq -e '[.Statement[].Sid] | (index("AllowSopsEdit") == null) and (index("AllowSopsDecrypt") != null)' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "fails and names the key ID when create-alias fails after create-key" {
    export AWS_STUB_FAIL_CALL="kms create-alias"
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"${KEY_ID}"* ]]
    [[ $output == *"schedule-key-deletion"* ]]
    run ! grep -q "enable-key-rotation" "${AWS_LOG}"
}

@test "fails when create-key fails" {
    export AWS_STUB_FAIL_CALL="kms create-key"
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Failed to create the key"* ]]
    run ! grep -q "create-alias" "${AWS_LOG}"
}

@test "fails when put-key-policy fails on reuse" {
    export AWS_STUB_EXISTS=true
    export AWS_STUB_FAIL_CALL="kms put-key-policy"
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"AccessDeniedException"* ]]
    grep -q "kms put-key-policy" "${AWS_LOG}"
    run ! grep -q "enable-key-rotation" "${AWS_LOG}"
}

@test "fails when reading the key state fails" {
    export AWS_STUB_EXISTS=true
    export AWS_STUB_FAIL_CALL="kms describe-key"
    export AWS_STUB_FAIL_QUERY="KeyState"
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Failed to read the key behind"* ]]
    run ! grep -q "put-key-policy" "${AWS_LOG}"
}

@test "fails when reading the key tags fails" {
    export AWS_STUB_EXISTS=true
    export AWS_STUB_FAIL_CALL="kms list-resource-tags"
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Failed to read the tags"* ]]
    run ! grep -q "put-key-policy" "${AWS_LOG}"
}

@test "fails when sts get-caller-identity fails" {
    export AWS_STUB_FAIL_CALL="sts get-caller-identity"
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"account ID"* ]]
    run ! grep -q "kms " "${AWS_LOG}"
}

@test "help exits 0" {
    run bash "${TARGET_SCRIPT}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"--alias"* ]]
}

@test "refuses to reuse a key in state PendingDeletion" {
    export AWS_STUB_EXISTS=true
    export AWS_STUB_STATE=PendingDeletion
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"PendingDeletion"* ]]
    run ! grep -q "put-key-policy" "${AWS_LOG}"
}

@test "refuses to reuse a key without the tag Purpose=sops" {
    export AWS_STUB_EXISTS=true
    export AWS_STUB_PURPOSE=None
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Purpose=sops"* ]]
    run ! grep -q "put-key-policy" "${AWS_LOG}"
}

@test "refuses to reuse an asymmetric key" {
    export AWS_STUB_EXISTS=true
    export AWS_STUB_SPEC=RSA_2048
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"SYMMETRIC_DEFAULT"* ]]
    run ! grep -q "put-key-policy" "${AWS_LOG}"
}

@test "rejects a malformed alias" {
    run bash "${TARGET_SCRIPT}" --alias "bad alias!" --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Invalid alias"* ]]
}

@test "rejects a malformed decrypt role ARN" {
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --decrypt-role-arn "arn:aws:iam::123456789012:user/ci" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Invalid IAM role ARN"* ]]
}

@test "rejects a malformed editor role ARN" {
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "role/developer" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Invalid IAM role ARN"* ]]
}

@test "rejects a malformed role ARN" {
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "not-an-arn" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Invalid IAM role ARN"* ]]
}

@test "rejects a missing alias" {
    run bash "${TARGET_SCRIPT}" --admin-role-arn "${ADMIN_ARN}" --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"--alias is required"* ]]
}

@test "rejects a role ARN from another account" {
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "arn:aws:iam::999999999999:role/admin" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"not in account 123456789012"* ]]
    run ! grep -q "kms " "${AWS_LOG}"
}

@test "rejects an alias under alias/aws/" {
    run bash "${TARGET_SCRIPT}" --alias alias/aws/sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"alias/aws/"* ]]
}

@test "rejects an option without a value" {
    run bash "${TARGET_SCRIPT}" --alias
    [ "$status" -ne 0 ]
    [[ $output == *"--alias requires a value"* ]]
}

@test "rejects an unknown option" {
    run bash "${TARGET_SCRIPT}" --unknown
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option"* ]]
}

@test "reports a missing aws CLI with a system-only PATH" {
    local system_path="/usr/bin:/bin"
    if PATH="${system_path}" command -v aws > /dev/null 2>&1; then
        skip "aws is installed in the system PATH"
    fi
    run env PATH="${system_path}" bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"Missing required tools"* ]]
}

@test "reports the key ID when describe-key fails after create-alias" {
    export AWS_STUB_FAIL_CALL="kms describe-key"
    export AWS_STUB_FAIL_ID_ONLY=true
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"was created but"* ]]
    [[ $output == *"${KEY_ID}"* ]]
    grep -q "kms create-alias" "${AWS_LOG}"
}

@test "reuses an existing alias and re-applies the policy to the resolved key ID" {
    export AWS_STUB_EXISTS=true
    run --separate-stderr bash "${TARGET_SCRIPT}" --alias alias/example-sops --admin-role-arn "${ADMIN_ARN}" \
        --decrypt-role-arn "${DECRYPT_ARN}" --region ap-northeast-1
    [ "$status" -eq 0 ]
    [ "$output" = "${KEY_ARN}" ]
    grep -q "kms put-key-policy .*--key-id ${KEY_ID} .*--policy file://" "${AWS_LOG}"
    grep -q "kms enable-key-rotation .*--key-id ${KEY_ID}" "${AWS_LOG}"
    run ! grep -q "kms create-key" "${AWS_LOG}"
}

@test "root statement names the caller account" {
    dry_run_policy --alias example-sops --admin-role-arn "${ADMIN_ARN}" --editor-role-arn "${EDITOR_ARN}"
    run jq -e '.Statement[] | select(.Sid == "EnableIamPolicies")
        | (.Principal.AWS == "arn:aws:iam::123456789012:root") and (.Action == "kms:*")' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "stops on a failure other than NotFoundException without creating a key" {
    export AWS_STUB_FAIL_CALL="kms describe-key"
    run bash "${TARGET_SCRIPT}" --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --editor-role-arn "${EDITOR_ARN}" --region ap-northeast-1
    [ "$status" -ne 0 ]
    [[ $output == *"AccessDeniedException"* ]]
    run ! grep -q "create-key" "${AWS_LOG}"
}

@test "uses AWS_REGION when --region is not given" {
    run --separate-stderr env AWS_REGION=eu-west-1 bash "${TARGET_SCRIPT}" --alias example-sops \
        --admin-role-arn "${ADMIN_ARN}" --editor-role-arn "${EDITOR_ARN}"
    [ "$status" -eq 0 ]
    grep -q "kms describe-key --region eu-west-1" "${AWS_LOG}"
    grep -q "kms create-key --region eu-west-1" "${AWS_LOG}"
}

@test "uses every repeated role ARN in the policy" {
    dry_run_policy --alias example-sops --admin-role-arn "${ADMIN_ARN}" \
        --admin-role-arn "arn:aws:iam::123456789012:role/admin2" \
        --editor-role-arn "${EDITOR_ARN}" --editor-role-arn "arn:aws:iam::123456789012:role/developer2"
    run jq -e '(.Statement[] | select(.Sid == "AllowKeyAdministration") | .Principal.AWS | length == 2)
        and (.Statement[] | select(.Sid == "AllowSopsEdit") | .Principal.AWS | length == 2)' <<< "${output}"
    [ "$status" -eq 0 ]
}
