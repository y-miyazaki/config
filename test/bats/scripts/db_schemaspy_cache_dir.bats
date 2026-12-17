#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/db/run_schemaspy.sh and scripts/db/install_schemaspy.sh (shared cache directory)
#
# Use cases:
# - the default cache directory is under the user cache, not the repository tree
# - SCHEMASPY_CACHE_DIR overrides the default
# - XDG_CACHE_HOME is honored when SCHEMASPY_CACHE_DIR is unset
# - install_schemaspy.sh and run_schemaspy.sh agree on the default location
# - download_file removes the partial file and fails when the download fails
# - download_postgresql_jdbc recreates the compatibility symlinks on a --force reinstall
# - download_dependencies downloads again when a cached jar does not match the pinned SHA-256
# - run_schemaspy reports the exit code and log path when SchemaSpy fails

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

RUN_SCHEMASPY="$(bats_workspace_root)/scripts/db/run_schemaspy.sh"
INSTALL_SCHEMASPY="$(bats_workspace_root)/scripts/db/install_schemaspy.sh"

@test "download_file removes the partial file and fails when the download fails" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    cat > "${BATS_TEST_TMPDIR}/bin/curl" << 'EOF'
#!/usr/bin/env bash
out=""
while [[ $# -gt 0 ]]; do
    [[ $1 == -o ]] && out="$2"
    shift
done
echo partial > "$out"
exit 22
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/curl"
    run bash -c "export PATH='${BATS_TEST_TMPDIR}/bin':\$PATH; source '${RUN_SCHEMASPY}'; download_file https://jdbc.postgresql.org/download/postgresql-42.7.5.jar '${BATS_TEST_TMPDIR}/x.jar'"
    [ "$status" -ne 0 ]
    [ ! -e "${BATS_TEST_TMPDIR}/x.jar" ]
    [ ! -e "${BATS_TEST_TMPDIR}/x.jar.part" ]
}

@test "install_schemaspy.sh and run_schemaspy.sh agree on the default location" {
    run bash -c "unset SCHEMASPY_CACHE_DIR XDG_CACHE_HOME; export HOME='${BATS_TEST_TMPDIR}/home'; source '${INSTALL_SCHEMASPY}'; echo \"\${INSTALL_DIR}\"; source '${RUN_SCHEMASPY}'; schemaspy_cache_dir"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "${BATS_TEST_TMPDIR}/home/.cache/schemaspy" ]
    [ "${lines[1]}" = "${lines[0]}" ]
}

@test "SCHEMASPY_CACHE_DIR overrides the default" {
    run bash -c "export SCHEMASPY_CACHE_DIR='${BATS_TEST_TMPDIR}/custom'; source '${RUN_SCHEMASPY}'; schemaspy_cache_dir"
    [ "$status" -eq 0 ]
    [ "$output" = "${BATS_TEST_TMPDIR}/custom" ]
}

@test "the default cache directory is under the user cache, not the repository tree" {
    run bash -c "unset SCHEMASPY_CACHE_DIR XDG_CACHE_HOME; export HOME='${BATS_TEST_TMPDIR}/home'; source '${RUN_SCHEMASPY}'; schemaspy_cache_dir"
    [ "$status" -eq 0 ]
    [ "$output" = "${BATS_TEST_TMPDIR}/home/.cache/schemaspy" ]
    [[ $output != *"$(bats_workspace_root)"* ]]
}

@test "XDG_CACHE_HOME is honored when SCHEMASPY_CACHE_DIR is unset" {
    run bash -c "unset SCHEMASPY_CACHE_DIR; export XDG_CACHE_HOME='${BATS_TEST_TMPDIR}/xdg'; source '${RUN_SCHEMASPY}'; schemaspy_cache_dir"
    [ "$status" -eq 0 ]
    [ "$output" = "${BATS_TEST_TMPDIR}/xdg/schemaspy" ]
}

@test "download_postgresql_jdbc recreates the compatibility symlinks on a force reinstall" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATS_TEST_TMPDIR}/cache"
    cat > "${BATS_TEST_TMPDIR}/bin/curl" << 'EOF'
#!/usr/bin/env bash
out=""
while [[ $# -gt 0 ]]; do
    [[ $1 == -o ]] && out="$2"
    shift
done
echo jar > "$out"
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/curl"
    run bash -c "export PATH='${BATS_TEST_TMPDIR}/bin':\$PATH; source '${INSTALL_SCHEMASPY}'; sha256_of() { echo 69020b3bd20984543e817393f2e6c01a890ef2e37a77dd11d6d8508181d079ab; }; INSTALL_DIR='${BATS_TEST_TMPDIR}/cache'; FORCE_INSTALL=true; DRY_RUN=false; download_postgresql_jdbc && download_postgresql_jdbc"
    [ "$status" -eq 0 ]
    [ -L "${BATS_TEST_TMPDIR}/cache/postgresql-jdbc.jar" ]
    [ -L "${BATS_TEST_TMPDIR}/cache/pgsql11-jdbc.jar" ]
}

@test "download_dependencies downloads again when a cached jar does not match the pinned SHA-256" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATS_TEST_TMPDIR}/cache"
    cat > "${BATS_TEST_TMPDIR}/bin/curl" << 'EOF'
#!/usr/bin/env bash
echo called >> "${CURL_LOG}"
exit 22
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/curl"
    echo tampered > "${BATS_TEST_TMPDIR}/cache/schemaspy-7.0.2.jar"
    echo tampered > "${BATS_TEST_TMPDIR}/cache/mysql-jdbc.jar"
    run bash -c "export PATH='${BATS_TEST_TMPDIR}/bin':\$PATH CURL_LOG='${BATS_TEST_TMPDIR}/curl.log' SCHEMASPY_CACHE_DIR='${BATS_TEST_TMPDIR}/cache'; source '${RUN_SCHEMASPY}'; SCHEMASPY_VERSION=7.0.2; DB_TYPE=mysql; download_dependencies"
    [ "$status" -ne 0 ]
    [ -s "${BATS_TEST_TMPDIR}/curl.log" ]
}

@test "run_schemaspy reports the exit code and log path when SchemaSpy fails" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    cat > "${BATS_TEST_TMPDIR}/bin/java" << 'EOF'
#!/usr/bin/env bash
echo "boom" >&2
exit 3
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/java"
    run bash -c "export PATH='${BATS_TEST_TMPDIR}/bin':\$PATH TMPDIR='${BATS_TEST_TMPDIR}'; source '${RUN_SCHEMASPY}'; set -eo pipefail; OUTPUT_DIR='${BATS_TEST_TMPDIR}/out'; DB_TYPE=mysql; DB_USER=u; DB_PASSWORD=p; DB_NAME=d; DB_THREADS=1; LOCAL_PORT=3306; SSL_MODE=disable; SCHEMA_NAME=''; SCHEMASPY_JAR=x.jar; JDBC_DRIVER=y.jar; DRY_RUN=false; run_schemaspy"
    [ "$status" -ne 0 ]
    [[ $output == *"SchemaSpy execution failed with exit code 3"* ]]
    [[ $output == *"Check log: ${BATS_TEST_TMPDIR}/out/schemaspy.log"* ]]
}
