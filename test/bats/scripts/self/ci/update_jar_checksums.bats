#!/usr/bin/env bats

# Tests for scripts/self/ci/update_jar_checksums.sh
#
# Use cases:
# - a failed download exits non-zero and leaves both files untouched
# - a JAR whose URL is already pinned is not downloaded
# - a workflow without the checksum input fails
# - a bumped version rewrites the pinned URL, its digest and the workflow checksum of that JAR only

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/shell_tool_mock.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    SCRIPT="${ROOT}/scripts/self/ci/update_jar_checksums.sh"
    LIBRARY="${BATS_TEST_TMPDIR}/pinned_download.sh"
    WORKFLOW="${BATS_TEST_TMPDIR}/cd-aws-schemaspy.yaml"
    cp "${ROOT}/scripts/db/lib/pinned_download.sh" "${LIBRARY}"
    cp "${ROOT}/.github/workflows/cd-aws-schemaspy.yaml" "${WORKFLOW}"
    export CURL_LOG="${BATS_TEST_TMPDIR}/curl.log"
    : > "${CURL_LOG}"
    mock_shell_tool_setup
    mock_tool_write curl << 'EOF'
#!/usr/bin/env bash
echo "$*" >> "${CURL_LOG}"
[[ -n ${CURL_FAIL:-} ]] && exit 22
printf 'jar-bytes' > "${@: -1}"
EOF
}

teardown() {
    mock_shell_tool_teardown
}

@test "a failed download exits non-zero and leaves both files untouched" {
    sed -i 's/^JDBC_VERSION_MYSQL=.*/JDBC_VERSION_MYSQL="99.1.2"/' "${LIBRARY}"
    before=$(cat "${LIBRARY}" "${WORKFLOW}")
    CURL_FAIL=1 run bash "${SCRIPT}" "${LIBRARY}" "${WORKFLOW}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"cannot download"* ]]
    [ "$(cat "${LIBRARY}" "${WORKFLOW}")" = "${before}" ]
}

@test "a JAR whose URL is already pinned is not downloaded" {
    run bash "${SCRIPT}" "${LIBRARY}" "${WORKFLOW}"
    [ "${status}" -eq 0 ]
    [ "$(grep -c '^current ' <<< "${output}")" -eq 4 ]
    [ ! -s "${CURL_LOG}" ]
    cmp "${LIBRARY}" "${ROOT}/scripts/db/lib/pinned_download.sh"
}

@test "a workflow without the checksum input fails" {
    sed -i 's/^JDBC_VERSION_MYSQL=.*/JDBC_VERSION_MYSQL="99.1.2"/' "${LIBRARY}"
    sed -i '/^      jdbc_mysql_checksum:/d' "${WORKFLOW}"
    run bash "${SCRIPT}" "${LIBRARY}" "${WORKFLOW}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"jdbc_mysql_checksum"* ]]
}

@test "a bumped version rewrites the pinned URL, its digest and the workflow checksum of that JAR only" {
    local hash var name input changed
    hash=$(printf 'jar-bytes' | sha256sum | cut -d' ' -f1)
    while read -r var name input; do
        cp "${ROOT}/scripts/db/lib/pinned_download.sh" "${LIBRARY}"
        cp "${ROOT}/.github/workflows/cd-aws-schemaspy.yaml" "${WORKFLOW}"
        sed -i "s/^${var}=.*/${var}=\"99.1.2\"/" "${LIBRARY}"
        run bash "${SCRIPT}" "${LIBRARY}" "${WORKFLOW}"
        echo "${name}: ${output}"
        [ "${status}" -eq 0 ]
        [ "$(grep -c '^updated ' <<< "${output}")" -eq 1 ]
        run bash -c "source '${LIBRARY}'; pinned_sha256 \"\$(artifact_url ${name})\""
        [ "${output}" = "${hash}" ]
        changed=$(diff "${ROOT}/.github/workflows/cd-aws-schemaspy.yaml" "${WORKFLOW}" | grep '^>' || true)
        [ "$(grep -c . <<< "${changed}")" -eq 1 ]
        [[ ${changed} == *"default: \"${hash}\" # pragma: allowlist secret" ]]
        # The changed default belongs to the checksum input of this JAR
        grep -A1 -E "^      ${input}:$" "${WORKFLOW}" | grep -qF "${hash}"
        # version, URL and digest: three changed lines in the library
        [ "$(diff "${ROOT}/scripts/db/lib/pinned_download.sh" "${LIBRARY}" | grep -c '^>')" -eq 3 ]
    done << 'EOF'
AWS_SDK_CORE_VERSION aws-sdk-core aws_sdk_core_checksum
JDBC_VERSION_MYSQL mysql jdbc_mysql_checksum
JDBC_VERSION_POSTGRESQL pgsql jdbc_postgresql_checksum
JDBC_VERSION_REDSHIFT redshift jdbc_redshift_checksum
EOF
}
