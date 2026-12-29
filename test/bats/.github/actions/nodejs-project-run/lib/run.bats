#!/usr/bin/env bats
# shellcheck disable=SC2016 # mock bodies expand when the mock runs

# Tests for .github/actions/nodejs-project-run/lib/run.sh
#
# Use cases:
# - a package_manager other than pnpm runs through npm
# - a task that reads stdin does not swallow the remaining projects
# - an unknown mode is rejected
# - a workspace without package.json fails
# - package.json under node_modules, dist, build and .git is ignored
# - package manager resolution: explicit input, lockfiles, packageManager field, default
# - pnpm version resolution: explicit input, packageManager field, default
# - a pnpm on PATH at the required version is used without Corepack; another version, or one with an integrity hash, goes through Corepack
# - precheck fails on a missing or out-of-sync lockfile and passes when in sync
# - test runs the package manager test command and stops at the first failing project
# - precheck stops at the first failing project and checks pnpm-lock.yaml for pnpm projects
# - audit writes text and JSON reports, keeps going after a failure and returns the last failure

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

RUN_SH="$(bats_workspace_root)/.github/actions/nodejs-project-run/lib/run.sh"

# setup: workspace repository plus stub npm, pnpm, corepack and node that log calls (no real tool is needed)
setup() {
    export GITHUB_WORKSPACE="${BATS_TEST_TMPDIR}/ws"
    export WORKSPACE_PATH="nodejs/app"
    export CALLS="${BATS_TEST_TMPDIR}/calls"
    export RUN_SH
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    bats_git_fresh_repo "${GITHUB_WORKSPACE}"
    mkdir -p "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}"
    : > "${CALLS}"
    # The stubs fail when FAIL_IN names the project directory and the first argument is FAIL_CMD; the status is RC_<project> (default 3)
    for tool in npm pnpm corepack; do
        cat > "${BATS_TEST_TMPDIR}/bin/${tool}" << STUB
#!/bin/bash
echo "${tool} \$* [\$(basename "\$PWD")]" >> "\${CALLS}"
case "\${FAIL_IN:-}" in *"\$(basename "\$PWD")"*) [[ "\$1" == "\${FAIL_CMD:-test}" ]] && rc_var="RC_\$(basename "\$PWD")" && exit "\${!rc_var:-3}";; esac
exit 0
STUB
        chmod +x "${BATS_TEST_TMPDIR}/bin/${tool}"
    done
    # node stub: print the pnpm version of the packageManager field in PACKAGE_JSON_PATH
    cat > "${BATS_TEST_TMPDIR}/bin/node" << 'STUB'
#!/bin/bash
sed -nE 's/.*"packageManager"[[:space:]]*:[[:space:]]*"pnpm@([^"]+)".*/\1/p' "${PACKAGE_JSON_PATH}" | tr -d '\n'
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/node"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# make_project <name> [lockfile]: create a project directory with a package.json and optional lockfile
make_project() {
    mkdir -p "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/$1"
    echo '{"name":"'"$1"'"}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/$1/package.json"
    if [[ -n ${2:-} ]]; then
        echo '{}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/$1/$2"
    fi
}

# run_task <VAR=value>...: run run.sh from the workspace root with the given environment
run_task() {
    run bash -c 'cd "${GITHUB_WORKSPACE}" && env "$@" bash "${RUN_SH}"' _ "$@"
}

@test "a package_manager other than pnpm runs through npm" {
    make_project a package-lock.json
    run_task MODE=test PACKAGE_MANAGER=yarn
    [ "${status}" -eq 0 ]
    grep -q '^npm test \[a\]$' "${CALLS}"
}

@test "a task that reads stdin does not swallow the remaining projects" {
    make_project a package-lock.json
    make_project b package-lock.json
    printf '%s\n' '#!/bin/bash' 'echo "npm $* [$(basename "$PWD")]" >> "${CALLS}"' 'cat > /dev/null' > "${BATS_TEST_TMPDIR}/bin/npm"
    run_task MODE=test PACKAGE_MANAGER=npm
    [ "${status}" -eq 0 ]
    grep -q '\[a\]' "${CALLS}"
    grep -q '\[b\]' "${CALLS}"
}

@test "a workspace without package.json fails" {
    run_task MODE=test
    [ "${status}" -eq 1 ]
    [[ ${output} == *"No package.json found under workspace"* ]]
}

@test "an unknown mode is rejected" {
    run_task MODE=deploy
    [ "${status}" -eq 1 ]
    [[ ${output} == *"mode must be precheck, test or audit"* ]]
}

@test "audit passes when every project is clean" {
    make_project a package-lock.json
    run_task MODE=audit AUDIT_LEVEL=critical
    [ "${status}" -eq 0 ]
    grep -q '^npm audit --audit-level=critical \[a\]$' "${CALLS}"
}

@test "audit returns the status of the last failing project" {
    make_project a package-lock.json
    make_project b package-lock.json
    run_task MODE=audit AUDIT_LEVEL=high "FAIL_IN=a b" FAIL_CMD=audit RC_a=4 RC_b=5
    # find order is not sorted: the exit status is that of the last failure reported
    local last
    last="$(grep -o 'exit [0-9]*)' <<< "${output}" | tail -n 1 | tr -dc '0-9')"
    [ "$(grep -c '::warning::Audit failed' <<< "${output}")" -eq 2 ]
    [ "${status}" -eq "${last}" ]
}

@test "audit writes both reports for every project and returns the last failure" {
    make_project a package-lock.json
    make_project b package-lock.json
    run_task MODE=audit AUDIT_LEVEL=high FAIL_IN=a FAIL_CMD=audit
    [ "${status}" -eq 3 ]
    [[ ${output} == *"::warning::Audit failed for ${WORKSPACE_PATH}/a (exit 3)"* ]]
    for project in a b; do
        [ -f "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/security/pkg-audit-nodejs-app-${project}.txt" ]
        [ -f "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/security/pkg-audit-nodejs-app-${project}.json" ]
    done
    grep -q '^npm audit --audit-level=high \[b\]$' "${CALLS}"
    grep -q '^npm audit --audit-level=high --json \[b\]$' "${CALLS}"
}

@test "package.json under node_modules, dist, build and .git is ignored" {
    make_project app package-lock.json
    for skipped in node_modules dist build .git; do
        make_project "app/${skipped}/pkg" package-lock.json
    done
    run_task MODE=test
    [ "${status}" -eq 0 ]
    [[ ${output} == *"completed for 1 project(s)"* ]]
}

@test "a pnpm on PATH at another version is prepared through corepack" {
    make_project p pnpm-lock.yaml
    printf '%s\n' '#!/bin/bash' '[[ $1 == --version ]] && echo 9.1.0' 'exit 0' > "${BATS_TEST_TMPDIR}/bin/pnpm"
    run_task MODE=test PNPM_VERSION=9.2.0
    [ "${status}" -eq 0 ]
    grep -q '^corepack prepare pnpm@9.2.0 --activate \[p\]$' "${CALLS}"
}

@test "a pnpm on PATH at the required version needs no corepack" {
    make_project p pnpm-lock.yaml
    echo '{"packageManager":"pnpm@9.2.0"}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/p/package.json"
    printf '%s\n' '#!/bin/bash' 'echo "pnpm $* [$(basename "$PWD")]" >> "${CALLS}"' '[[ $1 == --version ]] && echo 9.2.0' 'exit 0' > "${BATS_TEST_TMPDIR}/bin/pnpm"
    run_task MODE=test
    [ "${status}" -eq 0 ]
    run grep -q '^corepack ' "${CALLS}"
    [ "${status}" -ne 0 ]
    grep -q '^pnpm test \[p\]$' "${CALLS}"
}

@test "a pnpm version with an integrity hash always goes through corepack" {
    make_project p pnpm-lock.yaml
    echo '{"packageManager":"pnpm@9.2.0+sha512.abc"}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/p/package.json"
    printf '%s\n' '#!/bin/bash' '[[ $1 == --version ]] && echo 9.2.0' 'exit 0' > "${BATS_TEST_TMPDIR}/bin/pnpm"
    run_task MODE=test
    [ "${status}" -eq 0 ]
    grep -q '^corepack prepare pnpm@9.2.0+sha512.abc --activate \[p\]$' "${CALLS}"
}

@test "pnpm projects prepare pnpm with the resolved version before installing" {
    make_project p pnpm-lock.yaml
    run_task MODE=test PNPM_VERSION=9.2.0 PACKAGE_MANAGER=auto
    [ "${status}" -eq 0 ]
    grep -q '^corepack prepare pnpm@9.2.0 --activate \[p\]$' "${CALLS}"
    grep -q '^pnpm install --frozen-lockfile \[p\]$' "${CALLS}"
    grep -q '^pnpm test \[p\]$' "${CALLS}"
}

@test "precheck fails when the lockfile changes and passes when it is in sync" {
    make_project a package-lock.json
    bats_git_commit "${GITHUB_WORKSPACE}" init
    run_task MODE=precheck PACKAGE_MANAGER=npm
    [ "${status}" -eq 0 ]
    grep -q '^npm install --package-lock-only \[a\]$' "${CALLS}"
    echo '{"changed":true}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/a/package-lock.json"
    run_task MODE=precheck PACKAGE_MANAGER=npm
    [ "${status}" -eq 1 ]
    [[ ${output} == *"package-lock.json is out of sync in ${WORKSPACE_PATH}/a. Run 'npm install' locally"* ]]
}

@test "precheck fails when the lockfile is missing" {
    make_project a
    run_task MODE=precheck PACKAGE_MANAGER=npm
    [ "${status}" -eq 1 ]
    [[ ${output} == *"package-lock.json not found in ${WORKSPACE_PATH}/a"* ]]
}

@test "precheck stops at the first failing project and checks pnpm-lock.yaml for pnpm" {
    make_project a pnpm-lock.yaml
    make_project b pnpm-lock.yaml
    bats_git_commit "${GITHUB_WORKSPACE}" init
    echo '{"changed":true}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/a/pnpm-lock.yaml"
    echo '{"changed":true}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/b/pnpm-lock.yaml"
    run_task MODE=precheck PACKAGE_MANAGER=pnpm
    [ "${status}" -eq 1 ]
    [[ ${output} == *"pnpm-lock.yaml is out of sync in"* ]]
    [[ ${output} == *"Run 'pnpm install' locally"* ]]
    [ "$(grep -c '^pnpm install --lockfile-only' "${CALLS}")" -eq 1 ]
}

@test "resolve_package_manager honours input, lockfiles, packageManager field and default" {
    make_project a pnpm-lock.yaml
    make_project b package-lock.json
    make_project c
    echo '{"packageManager":"pnpm@9.1.0"}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/c/package.json"
    make_project d
    local dir
    for case in "a:auto:pnpm" "b:auto:npm" "c:auto:pnpm" "d:auto:npm" "a:npm:npm" "a::pnpm"; do
        IFS=: read -r dir requested expected <<< "${case}"
        run bash -c 'cd "${GITHUB_WORKSPACE}" && source "${RUN_SH}" && PACKAGE_MANAGER="$1" resolve_package_manager "${WORKSPACE_PATH}/$2"' _ "${requested}" "${dir}"
        [ "${status}" -eq 0 ]
        [ "${output}" = "${expected}" ]
    done
}

@test "resolve_pnpm_version prefers input, then packageManager, then the default" {
    make_project a
    echo '{"packageManager":"pnpm@8.6.0"}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/a/package.json"
    run bash -c 'cd "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/a" && source "${RUN_SH}" && PNPM_VERSION=10.0.0 resolve_pnpm_version'
    [ "${output}" = "10.0.0" ]
    run bash -c 'cd "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/a" && source "${RUN_SH}" && PNPM_VERSION="" resolve_pnpm_version'
    [ "${output}" = "8.6.0" ]
    echo '{}' > "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/a/package.json"
    run bash -c 'cd "${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/a" && source "${RUN_SH}" && PNPM_VERSION="" resolve_pnpm_version'
    [ "${output}" = "9.15.0" ]
}

@test "test mode stops at the first failing project" {
    make_project a package-lock.json
    make_project b package-lock.json
    run_task MODE=test "FAIL_IN=a b"
    [ "${status}" -eq 3 ]
    [ "$(grep -c '^npm test' "${CALLS}")" -eq 1 ]
}

@test "precheck activates the requested pnpm version without installing" {
    make_project a pnpm-lock.yaml
    run_task MODE=precheck PNPM_VERSION=9.15.0
    [ "${status}" -eq 0 ]
    grep -q '^corepack prepare pnpm@9.15.0 --activate \[a\]$' "${CALLS}"
    run grep -q 'frozen-lockfile' "${CALLS}"
    [ "${status}" -ne 0 ]
}
