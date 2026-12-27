#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031

# Tests for .github/workflows/cd-aws-schemaspy.yaml
#
# Use cases:
# - MySQL maps db_ssl_mode to sslMode, so a required TLS connection never falls back to plaintext
# - MySQL and Redshift refuse an unknown db_ssl_mode before SchemaSpy starts
# - PostgreSQL passes db_ssl_mode through as sslmode
# - Redshift keeps ssl=true for every mode except disable and false

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/workflow.bash"

WORKFLOW="$(bats_workspace_root)/.github/workflows/cd-aws-schemaspy.yaml"

setup() {
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATS_TEST_TMPDIR}/work"
    printf '#!/bin/bash\nprintf "arg:%%s\\n" "$@"\n' > "${BATS_TEST_TMPDIR}/bin/java"
    chmod +x "${BATS_TEST_TMPDIR}/bin/java"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
    export DB_HOST=db.example.com DB_NAME=app DB_PORT=1234 DB_USER=user DB_PASSWORD=dummy DB_THREADS=3
    export LOCAL_PORT="" SCHEMA_NAME="" SCHEMASPY_IMAGEFORMAT=svg USE_BASTION=false
}

# Run the SchemaSpy step with a mock java that prints its arguments; $1 database type, $2 db_ssl_mode
run_schemaspy() {
    workflow_run_block "${WORKFLOW}" "Exec SchemaSpy" > "${BATS_TEST_TMPDIR}/step.sh"
    DB_TYPE="$1" DB_SSL_MODE="$2" run bash -c "cd '${BATS_TEST_TMPDIR}/work' && bash -e '${BATS_TEST_TMPDIR}/step.sh'"
}

@test "mysql maps every ssl mode to sslMode" {
    local pair
    for pair in require:REQUIRED true:REQUIRED verify-ca:VERIFY_CA verify-full:VERIFY_IDENTITY disable:DISABLED false:DISABLED; do
        run_schemaspy mysql "${pair%%:*}"
        [ "$status" -eq 0 ]
        [[ $output == *"arg:sslMode\\=${pair#*:}"* ]]
        [[ $output != *"useSSL"* ]]
    done
}

@test "mysql and redshift refuse an unknown ssl mode" {
    local db_type
    for db_type in mysql redshift; do
        run_schemaspy "${db_type}" "prefer"
        [ "$status" -eq 1 ]
        [[ $output == *"Invalid db_ssl_mode"* ]]
        [[ $output != *"arg:"* ]]
    done
}

@test "pgsql passes the ssl mode through" {
    run_schemaspy pgsql "verify-full"
    [ "$status" -eq 0 ]
    [[ $output == *"arg:sslmode\\=verify-full"* ]]
}

@test "redshift keeps ssl on for every mode except disable and false" {
    local pair
    for pair in require:ssl=true true:ssl=true "verify-full:ssl=true&sslmode=verify-full" "verify-ca:ssl=true&sslmode=verify-ca" disable:ssl=false false:ssl=false; do
        run_schemaspy redshift "${pair%%:*}"
        [ "$status" -eq 0 ]
        grep -Fx "arg:app?${pair#*:}" <<< "${output}"
    done
}
