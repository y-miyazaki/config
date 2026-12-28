#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/db/install_schemaspy.sh
#
# Use cases:
# - a JDBC driver is requested at the version pinned in lib/pinned_download.sh
# - a JDBC version bumped without a new SHA-256 is refused before anything is downloaded
# - a SchemaSpy version without a pinned SHA-256 is refused before anything is downloaded
# - an already installed SchemaSpy jar that does not match the pinned SHA-256 is downloaded again
# - a downloaded SchemaSpy jar whose SHA-256 differs from the pinned value is not installed
# - --help works without SCHEMASPY_CACHE_DIR and shows the variable name

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    SCRIPT="$(bats_workspace_root)/scripts/db/install_schemaspy.sh"
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    CURL_LOG="${BATS_TEST_TMPDIR}/curl.log"
    INSTALL_DIR="${BATS_TEST_TMPDIR}/cache"
    mkdir -p "${MOCK_BIN}" "${INSTALL_DIR}"
    cat > "${MOCK_BIN}/curl" << 'EOF2'
#!/usr/bin/env bash
out=""
while [[ $# -gt 0 ]]; do
    [[ $1 == -o ]] && out="$2"
    shift
done
echo called >> "${CURL_LOG}"
echo not-the-real-jar > "${out}"
EOF2
    chmod +x "${MOCK_BIN}/curl"
    export CURL_LOG
    export PATH="${MOCK_BIN}:${PATH}"
}

@test "install_schemaspy refuses a JDBC version bumped without a new SHA-256" {
    run bash -c "source '${SCRIPT}'; INSTALL_DIR='${INSTALL_DIR}'; JDBC_VERSION_MYSQL=99.1.2; download_mysql_jdbc"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"No pinned SHA-256"*"mysql-connector-j-99.1.2.jar"* ]]
    [ ! -e "${CURL_LOG}" ]
}

@test "install_schemaspy requests each JDBC driver at the pinned version" {
    local pair url
    # shellcheck source=/dev/null
    source "$(bats_workspace_root)/scripts/db/lib/pinned_download.sh"
    for pair in mysql:mysql pgsql:postgresql redshift:redshift; do
        url="$(artifact_url "${pair%%:*}")"
        run bash -c "source '${SCRIPT}'; INSTALL_DIR='${INSTALL_DIR}'; download_file() { echo \"url=\$1\"; : > \"\$2\"; }; download_${pair##*:}_jdbc"
        [ "${status}" -eq 0 ]
        [[ ${output} == *"url=${url}"* ]]
    done
}

@test "install_schemaspy --help works without SCHEMASPY_CACHE_DIR and shows the variable name" {
    run env -u SCHEMASPY_CACHE_DIR bash "${SCRIPT}" --help
    [ "$status" -eq 0 ]
    # shellcheck disable=SC2016 # the literal variable name is the expected help text
    [[ $output == *'default: $SCHEMASPY_CACHE_DIR or '* ]]
}

@test "install_schemaspy refuses a SchemaSpy version without a pinned SHA-256" {
    run bash "${SCRIPT}" --skip-java --skip-graphviz --skip-jdbc --install-dir "${INSTALL_DIR}" --schemaspy-version 0.0.0
    [ "${status}" -ne 0 ]
    [[ ${output} == *"No pinned SHA-256"* ]]
    [ ! -e "${CURL_LOG}" ]
    [ ! -e "${INSTALL_DIR}/schemaspy-0.0.0.jar" ]
}

@test "install_schemaspy does not install a jar whose SHA-256 differs from the pinned value" {
    run bash "${SCRIPT}" --skip-java --skip-graphviz --skip-jdbc --install-dir "${INSTALL_DIR}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"SHA-256 mismatch"* ]]
    [ -s "${CURL_LOG}" ]
    [ -z "$(ls -A "${INSTALL_DIR}")" ]
}

@test "install_schemaspy downloads again when the installed jar does not match the pinned SHA-256" {
    echo tampered > "${INSTALL_DIR}/schemaspy-7.0.2.jar"
    run bash "${SCRIPT}" --skip-java --skip-graphviz --skip-jdbc --install-dir "${INSTALL_DIR}"
    [ -s "${CURL_LOG}" ]
    [[ ${output} != *"already downloaded"* ]]
}
