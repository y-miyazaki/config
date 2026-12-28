#!/usr/bin/env bats

# Tests for scripts/db/run_schemaspy.sh
#
# Use cases:
# - download_dependencies requests the JDBC driver and SchemaSpy at the versions pinned in lib/pinned_download.sh
# - download_dependencies refuses an unsupported database type
# - validate_parameters refuses verify-full, which can never match the localhost tunnel, and points to verify-ca
# - validate_parameters accepts every other documented SSL mode and refuses an unknown one

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

SCRIPT="$(bats_workspace_root)/scripts/db/run_schemaspy.sh"

# Run validate_parameters with one SSL mode; $1 SSL mode
run_validate() {
    run bash -c "source '${SCRIPT}'; ENVIRONMENT=dev; DB_NAME=app; SSL_MODE='$1'; validate_parameters"
}

# Print the URLs download_dependencies requests; $1 database type
run_download() {
    run bash -c "export SCHEMASPY_CACHE_DIR='${BATS_TEST_TMPDIR}/cache'; source '${SCRIPT}'; download_file() { echo \"url=\$1\"; }; DB_TYPE='$1'; download_dependencies"
}

@test "download_dependencies refuses an unsupported database type" {
    run_download oracle
    [ "$status" -ne 0 ]
    [[ $output == *"Unsupported database type: oracle"* ]]
}

@test "download_dependencies requests the JDBC driver at the pinned version" {
    local db_type name url
    # shellcheck source=/dev/null
    source "$(bats_workspace_root)/scripts/db/lib/pinned_download.sh"
    for db_type in pgsql pgsql11 redshift mysql; do
        name="${db_type%11}"
        url="$(artifact_url "${name}")"
        run_download "${db_type}"
        [ "$status" -eq 0 ]
        [[ $output == *"url=${url}"* ]]
        [[ $output == *"url=https://github.com/schemaspy/schemaspy/releases/download/${SCHEMASPY_DEFAULT_TAG}/schemaspy-app.jar"* ]]
    done
}

@test "validate_parameters accepts require, verify-ca and disable" {
    local mode
    for mode in require verify-ca disable; do
        run_validate "${mode}"
        [ "$status" -eq 0 ]
    done
}

@test "validate_parameters refuses an unknown ssl mode" {
    run_validate prefer
    [ "$status" -ne 0 ]
    [[ $output == *"Invalid --ssl-mode"* ]]
}

@test "validate_parameters refuses verify-full and points to verify-ca" {
    run_validate verify-full
    [ "$status" -ne 0 ]
    [[ $output == *"localhost"*"verify-ca"* ]]
}
