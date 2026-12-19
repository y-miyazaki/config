#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031

bats_require_minimum_version 1.5.0

# Tests for .github/actions/github-release-install/action.yml
#
# Use cases:
# - extract_dir keeps the whole archive, adds <dir>/<extract_dir> to PATH and leaves the binary next to its files
# - extract_dir rejects an asset that is not a .tar.gz or .tgz archive
# - extract_dir rejects an absolute path and a path with ..
# - the checksum is verified before anything is extracted, and a mismatch fails
# - without extract_dir only the binary is moved to the bin dir
# - add_v_prefix=false keeps a tag without a v prefix in the download URL

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

ACTION_YML="$(bats_workspace_root)/.github/actions/github-release-install/action.yml"

# Print the run script of the step named $1, with the YAML indentation removed.
step_script() {
    awk -v name="$1" '
        $0 ~ "^    - name: " name "$" { in_step = 1; next }
        in_step && /^    - name: / { exit }
        in_step && /^      run: \|/ { in_run = 1; next }
        in_step && in_run { sub(/^        /, ""); print }
    ' "${ACTION_YML}"
}

setup() {
    export RUNNER_TEMP="${BATS_TEST_TMPDIR}/runner"
    export GITHUB_PATH="${BATS_TEST_TMPDIR}/github_path"
    export DL_DIR="${BATS_TEST_TMPDIR}/dl"
    export BIN_DIR="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${RUNNER_TEMP}" "${DL_DIR}" "${BIN_DIR}"
    : > "${GITHUB_PATH}"
    export BINARY="tool"
    export ASSET="tool-dist.tar.gz"
    export EXTRACT_DIR=""

    mkdir -p "${BATS_TEST_TMPDIR}/src/tooldir"
    printf '#!/bin/sh\necho tool\n' > "${BATS_TEST_TMPDIR}/src/tooldir/tool"
    printf 'data\n' > "${BATS_TEST_TMPDIR}/src/tooldir/helper.txt"
    tar -czf "${DL_DIR}/${ASSET}" -C "${BATS_TEST_TMPDIR}/src" tooldir
    CHECKSUM="$(sha256sum "${DL_DIR}/${ASSET}" | cut -d' ' -f1)"
    export CHECKSUM
    step_script "Verify and install" > "${BATS_TEST_TMPDIR}/install.sh"
}

@test "add_v_prefix=false keeps a tag without a v prefix" {
    local script
    script="$(awk '
        /^    - name: Resolve asset$/ { in_step = 1; next }
        in_step && /^    - name: / { exit }
        in_step && /^      run: \|/ { in_run = 1; next }
        in_step && in_run { sub(/^        /, ""); print }
    ' "${ACTION_YML}")"
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/out"
    : > "${GITHUB_OUTPUT}"

    run env ADD_V_PREFIX=false ASSET_PATTERN="x.tar.gz" BINARY=x STRIP_V_PREFIX=false VERSION=0.28.1 bash -c "${script}"
    [ "$status" -eq 0 ]
    grep -q '^dl_version=0.28.1$' "${GITHUB_OUTPUT}"

    run env ADD_V_PREFIX=true ASSET_PATTERN="x.tar.gz" BINARY=x STRIP_V_PREFIX=false VERSION=0.28.1 bash -c "${script}"
    [ "$status" -eq 0 ]
    grep -q '^dl_version=v0.28.1$' "${GITHUB_OUTPUT}"
}

@test "checksum mismatch fails before anything is extracted" {
    export CHECKSUM="0000000000000000000000000000000000000000000000000000000000000000" # pragma: allowlist secret
    export EXTRACT_DIR="tooldir"

    run bash "${BATS_TEST_TMPDIR}/install.sh"
    [ "$status" -ne 0 ]
    [ ! -e "${RUNNER_TEMP}/tool-dist" ]
}

@test "extract_dir keeps the whole archive and adds the directory to PATH" {
    export EXTRACT_DIR="tooldir"

    run bash "${BATS_TEST_TMPDIR}/install.sh"
    [ "$status" -eq 0 ]
    [ -x "${RUNNER_TEMP}/tool-dist/tooldir/tool" ]
    [ -f "${RUNNER_TEMP}/tool-dist/tooldir/helper.txt" ]
    grep -qx "${RUNNER_TEMP}/tool-dist/tooldir" "${GITHUB_PATH}"
}

@test "extract_dir rejects an absolute path and a path with .." {
    for bad in "/etc" "../x" "a/../../x"; do
        export EXTRACT_DIR="${bad}"
        run bash "${BATS_TEST_TMPDIR}/install.sh"
        [ "$status" -ne 0 ]
        [[ $output == *"extract_dir must be a relative path"* ]]
    done
}

@test "extract_dir rejects an asset that is not a tar.gz archive" {
    export EXTRACT_DIR="tooldir"
    export ASSET="tool-dist.zip"
    cp "${DL_DIR}/tool-dist.tar.gz" "${DL_DIR}/${ASSET}"
    CHECKSUM="$(sha256sum "${DL_DIR}/${ASSET}" | cut -d' ' -f1)"
    export CHECKSUM

    run bash "${BATS_TEST_TMPDIR}/install.sh"
    [ "$status" -ne 0 ]
    [[ $output == *"extract_dir supports .tar.gz and .tgz assets only"* ]]
}

@test "without extract_dir only the binary is moved to the bin dir" {
    mkdir -p "${BATS_TEST_TMPDIR}/flat"
    printf '#!/bin/sh\necho tool\n' > "${BATS_TEST_TMPDIR}/flat/tool"
    tar -czf "${DL_DIR}/${ASSET}" -C "${BATS_TEST_TMPDIR}/flat" tool
    CHECKSUM="$(sha256sum "${DL_DIR}/${ASSET}" | cut -d' ' -f1)"
    export CHECKSUM

    run bash "${BATS_TEST_TMPDIR}/install.sh"
    [ "$status" -eq 0 ]
    [ -x "${BIN_DIR}/tool" ]
    [ ! -s "${GITHUB_PATH}" ]
}
