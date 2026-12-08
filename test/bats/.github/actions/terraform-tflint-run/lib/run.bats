#!/usr/bin/env bats

# Tests for .github/actions/terraform-tflint-run/lib/run.sh
#
# Use cases:
# - an unknown mode is rejected
# - config priority: explicit path, explicit path under the workspace, component .tflint.hcl, root .tflint.hcl, else empty
# - a missing explicit config path fails
# - modules lints each directory holding .tf files with module config, else the resolved config, else the root config
# - modules runs tflint --init before each module and ignores its failure
# - modules stops at the first failing module
# - modules does nothing when the modules path is empty or missing

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    export WORK="${BATS_TEST_TMPDIR}/repo"
    export GITHUB_WORKSPACE="${WORK}"
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github_output"
    export CALLS="${BATS_TEST_TMPDIR}/calls"
    RUN_SH="$(bats_workspace_root)/.github/actions/terraform-tflint-run/lib/run.sh"
    export RUN_SH
    mkdir -p "${WORK}" "${BATS_TEST_TMPDIR}/bin"
    : > "${GITHUB_OUTPUT}"
    : > "${CALLS}"
    # tflint stub: log the arguments; exit 1 when they contain FAIL_ON
    cat > "${BATS_TEST_TMPDIR}/bin/tflint" << 'STUB'
#!/bin/bash
echo "tflint $*" >> "${CALLS}"
[[ "$*" == *"${FAIL_ON:-@@none@@}"* ]] && exit 1
exit 0
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/tflint"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# run_mode <VAR=value>...: run run.sh from the repo root with the given environment
run_mode() {
    run bash -c 'cd "${WORK}" && env "$@" bash "${RUN_SH}"' _ "$@"
}

@test "a missing explicit config path fails" {
    run_mode MODE=config TFLINT_CONFIG_PATH=nope.hcl TERRAFORM_PATH=infra
    [ "${status}" -eq 1 ]
    [[ ${output} == *"TFLINT_CONFIG_PATH not found: nope.hcl"* ]]
}

@test "an unknown mode is rejected" {
    run_mode MODE=lint
    [ "${status}" -eq 1 ]
    [[ ${output} == *"mode must be config or modules"* ]]
}

@test "config falls back from the component file to the root file to empty" {
    mkdir -p "${WORK}/infra"
    run_mode MODE=config TERRAFORM_PATH=infra
    grep -qxF 'path=' "${GITHUB_OUTPUT}"
    : > "${WORK}/.tflint.hcl"
    run_mode MODE=config TERRAFORM_PATH=infra
    grep -qxF "path=${WORK}/.tflint.hcl" "${GITHUB_OUTPUT}"
    : > "${WORK}/infra/.tflint.hcl"
    run_mode MODE=config TERRAFORM_PATH=infra
    grep -qxF "path=${WORK}/infra/.tflint.hcl" "${GITHUB_OUTPUT}"
}

@test "config prefers an explicit path as given, then relative to the workspace" {
    mkdir -p "${WORK}/infra" "${BATS_TEST_TMPDIR}/elsewhere"
    : > "${WORK}/infra/.tflint.hcl"
    : > "${WORK}/custom.hcl"
    run_mode MODE=config TERRAFORM_PATH=infra TFLINT_CONFIG_PATH=custom.hcl
    [ "${status}" -eq 0 ]
    grep -qxF "path=${WORK}/custom.hcl" "${GITHUB_OUTPUT}"
    : > "${GITHUB_OUTPUT}"
    run bash -c 'cd "${BATS_TEST_TMPDIR}/elsewhere" && MODE=config TERRAFORM_PATH=infra TFLINT_CONFIG_PATH=custom.hcl bash "${RUN_SH}"'
    [ "${status}" -eq 0 ]
    grep -qxF "path=${WORK}/custom.hcl" "${GITHUB_OUTPUT}"
}

@test "modules does nothing when the modules path is empty or missing" {
    run_mode MODE=modules MODULES_PATH=
    [ "${status}" -eq 0 ]
    run_mode MODE=modules MODULES_PATH=nodir
    [ "${status}" -eq 0 ]
    [ ! -s "${CALLS}" ]
}

@test "modules lints each directory with module config, then resolved config, then root config" {
    mkdir -p "${WORK}/modules/a" "${WORK}/modules/b"
    : > "${WORK}/modules/a/main.tf"
    : > "${WORK}/modules/b/main.tf"
    : > "${WORK}/modules/a/.tflint.hcl"
    run_mode MODE=modules MODULES_PATH=modules TFLINT_RESOLVED_CONFIG=/resolved.hcl
    [ "${status}" -eq 0 ]
    grep -qxF "tflint -f compact --chdir modules/a --config ${WORK}/modules/a/.tflint.hcl" "${CALLS}"
    grep -qxF "tflint -f compact --chdir modules/b --config /resolved.hcl" "${CALLS}"
    : > "${CALLS}"
    : > "${WORK}/.tflint.hcl"
    run_mode MODE=modules MODULES_PATH=modules TFLINT_RESOLVED_CONFIG=
    grep -qxF "tflint -f compact --chdir modules/b --config ${WORK}/.tflint.hcl" "${CALLS}"
}

@test "modules runs tflint --init before each module and ignores its failure" {
    mkdir -p "${WORK}/modules/a"
    : > "${WORK}/modules/a/main.tf"
    run_mode MODE=modules MODULES_PATH=modules FAIL_ON=--init
    [ "${status}" -eq 0 ]
    [ "$(sed -n 1p "${CALLS}")" = "tflint --init -f compact --chdir modules/a" ]
    [ "$(sed -n 2p "${CALLS}")" = "tflint -f compact --chdir modules/a" ]
}

@test "modules stops at the first failing module" {
    mkdir -p "${WORK}/modules/a" "${WORK}/modules/b"
    : > "${WORK}/modules/a/main.tf"
    : > "${WORK}/modules/b/main.tf"
    run_mode MODE=modules MODULES_PATH=modules FAIL_ON="--chdir modules/a"
    [ "${status}" -eq 1 ]
    [ "$(grep -c 'modules/b' "${CALLS}" || true)" -eq 0 ]
}
