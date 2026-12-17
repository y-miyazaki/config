#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/schemaspy-bastion-connect/lib/connect.sh
#
# Use cases:
# - connect.sh downloads the pinned plugin .deb and .deb.sig from a versioned URL, verifies, installs
# - connect.sh never uses the mutable "latest" URL
# - connect.sh aborts before dpkg when the signature does not verify
# - connect.sh aborts before dpkg when the signer key fingerprint differs from the pin
# - connect.sh aborts before any download when the plugin version is empty or malformed
# - connect.sh aborts when a download fails
# - connect.sh rejects an invalid bastion instance ID after the plugin install
# - the pinned signer key file imports with the pinned fingerprint (skipped without gpg)

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

ACTION_DIR="$(bats_workspace_root)/.github/actions/schemaspy-bastion-connect"
CONNECT_SCRIPT="${ACTION_DIR}/lib/connect.sh"
PINNED_FPR="7959637124CE093AD501D47A2C4D4AFF6F6757EE" # pragma: allowlist secret

setup() {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    CALLS="${BATS_TEST_TMPDIR}/calls"
    mkdir -p "${MOCK_BIN}"
    : > "${CALLS}"
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github_output"
    : > "${GITHUB_OUTPUT}"

    cat > "${MOCK_BIN}/curl" << 'EOF2'
#!/usr/bin/env bash
echo "curl $*" >> "${CALLS}"
[[ ${MOCK_CURL_FAIL:-} == "1" ]] && exit 22
while [[ $# -gt 0 ]]; do
    if [[ $1 == "-o" ]]; then
        echo mock > "$2"
    fi
    shift
done
EOF2
    cat > "${MOCK_BIN}/gpg" << 'EOF2'
#!/usr/bin/env bash
echo "gpg $*" >> "${CALLS}"
case " $* " in
    *" --verify "*) [[ ${MOCK_VERIFY:-ok} == "ok" ]] ;;
    *" --fingerprint"*) echo "pub:u:256:19:2C4D4AFF6F6757EE:::::::"; echo "fpr:::::::::${MOCK_FPR}:" ;;
    *) exit 0 ;;
esac
EOF2
    cat > "${MOCK_BIN}/sudo" << 'EOF2'
#!/usr/bin/env bash
echo "sudo $*" >> "${CALLS}"
EOF2
    cat > "${MOCK_BIN}/aws" << 'EOF2'
#!/usr/bin/env bash
echo "aws $*" >> "${CALLS}"
EOF2
    chmod +x "${MOCK_BIN}"/*
}

connect_run() {
    run env PATH="${MOCK_BIN}:${PATH}" CALLS="${CALLS}" \
        MOCK_FPR="${MOCK_FPR:-${PINNED_FPR}}" MOCK_VERIFY="${MOCK_VERIFY:-ok}" \
        MOCK_CURL_FAIL="${MOCK_CURL_FAIL:-}" \
        BASTION_INSTANCE_ID="${BASTION_INSTANCE_ID:-i-0abc}" BASTION_TAG_NAME="*bastion*" \
        SESSION_MANAGER_PLUGIN_VERSION="${SESSION_MANAGER_PLUGIN_VERSION-1.2.896.0}" \
        bash "${CONNECT_SCRIPT}"
}

@test "connect.sh aborts before any download when the plugin version is empty or malformed" {
    SESSION_MANAGER_PLUGIN_VERSION=""
    connect_run
    [ "$status" -ne 0 ]
    [[ ${output} == *"invalid session_manager_plugin_version"* ]]
    SESSION_MANAGER_PLUGIN_VERSION="latest"
    connect_run
    [ "$status" -ne 0 ]
    [ ! -s "${CALLS}" ]
}

@test "connect.sh aborts before dpkg when the signature does not verify" {
    MOCK_VERIFY="bad"
    connect_run
    [ "$status" -ne 0 ]
    [[ ${output} == *"signature verification failed"* ]]
    run grep -q "dpkg" "${CALLS}"
    [ "$status" -ne 0 ]
}

@test "connect.sh aborts before dpkg when the signer key fingerprint differs" {
    MOCK_FPR="0000000000000000000000000000000000000000"
    connect_run
    [ "$status" -ne 0 ]
    [[ ${output} == *"fingerprint mismatch"* ]]
    run grep -q "dpkg" "${CALLS}"
    [ "$status" -ne 0 ]
}

@test "connect.sh aborts when a download fails" {
    MOCK_CURL_FAIL=1
    connect_run
    [ "$status" -ne 0 ]
    run grep -q "dpkg" "${CALLS}"
    [ "$status" -ne 0 ]
}

@test "connect.sh installs the verified pinned plugin from versioned URLs only" {
    connect_run
    [ "$status" -eq 0 ]
    grep -q "plugin/1.2.896.0/ubuntu_64bit/session-manager-plugin.deb " "${CALLS}"
    grep -q "plugin/1.2.896.0/ubuntu_64bit/session-manager-plugin.deb.sig " "${CALLS}"
    run grep -q "/latest/" "${CALLS}"
    [ "$status" -ne 0 ]
    grep -q "^sudo dpkg -i " "${CALLS}"
    grep -Fx "bastion_id=i-0abc" "${GITHUB_OUTPUT}"
}

@test "connect.sh rejects an invalid bastion instance ID after the plugin install" {
    BASTION_INSTANCE_ID="bad id"
    connect_run
    [ "$status" -ne 0 ]
    [[ ${output} == *"invalid bastion_instance_id"* ]]
}

@test "pinned signer key file imports with the pinned fingerprint" {
    command -v gpg > /dev/null || skip "gpg not installed"
    # Real gpg is needed here; the mock dir is not on PATH.
    local gh="${BATS_TEST_TMPDIR}/gnupg"
    mkdir -m 700 "${gh}"
    GNUPGHOME="${gh}" gpg --batch --quiet --import "${ACTION_DIR}/lib/internal/session-manager-plugin.gpg"
    run env GNUPGHOME="${gh}" gpg --batch --with-colons --fingerprint
    [[ ${output} == *"fpr:::::::::${PINNED_FPR}:"* ]]
}
