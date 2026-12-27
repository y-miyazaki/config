#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031 # mock bodies expand when the mock runs

# Tests for the inline shell of .github/workflows/ci-*.yaml
#
# Use cases:
# - ci-aws-terraform decides in the same way in every job whether the cached providers can be reused
# - ci-go fails when govulncheck itself fails and only warns when it finds vulnerabilities
# - ci-security runs the dependency review when the compare API answers, skips it on 403/404, and fails otherwise
# - ci-shell-script lists tracked scripts one per line, dot directories included, and honours ! exclusions

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/workflow.bash"

WORKFLOWS="$(bats_workspace_root)/.github/workflows"

setup() {
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/output" GITHUB_REPOSITORY="owner/repo"
    : > "${GITHUB_OUTPUT}"
    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATS_TEST_TMPDIR}/work"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# Write a mock command; $1 name, $2 body
mock_command() {
    printf '#!/bin/bash\n%s\n' "$2" > "${BATS_TEST_TMPDIR}/bin/$1"
    chmod +x "${BATS_TEST_TMPDIR}/bin/$1"
}

# Run one step of a workflow in the work directory; $1 workflow file, $2 step name
run_step() {
    workflow_run_block "${WORKFLOWS}/$1" "$2" > "${BATS_TEST_TMPDIR}/step.sh"
    run bash -c "cd '${BATS_TEST_TMPDIR}/work' && bash -e '${BATS_TEST_TMPDIR}/step.sh'"
}

@test "ci-aws-terraform uses one provider cache check in every job" {
    # Each job runs on its own runner, so the check is repeated inline; the copies must not drift apart
    local checks
    checks="$(awk '
        /providers_dir="/ { on = 1; block = "" }
        on { block = block $0 "|" }
        on && /; then$/ { print block; on = 0 }
    ' "${WORKFLOWS}/ci-aws-terraform.yaml")"
    [ "$(wc -l <<< "${checks}")" -eq "$(grep -c 'name: Exec Terraform init$' "${WORKFLOWS}/ci-aws-terraform.yaml")" ]
    [ "$(sort -u <<< "${checks}" | wc -l)" -eq 1 ]
    [[ ${checks} == *'INIT_CACHE_HIT'* ]]
}

@test "ci-go govulncheck step fails on a tool error and warns on vulnerabilities" {
    local rc
    export COMPONENT=base
    for rc in 0 3; do
        mock_command govulncheck "[[ \$1 == -format=json ]] || exit ${rc}"
        run_step ci-go.yaml "Exec govulncheck (save artifacts)"
        [ "$status" -eq 0 ]
    done
    [[ ${output} == *"::warning::govulncheck found vulnerabilities"* ]]
    mock_command govulncheck '[[ $1 == -format=json ]] || exit 1'
    run_step ci-go.yaml "Exec govulncheck (save artifacts)"
    [ "$status" -eq 1 ]
    mock_command govulncheck "exit 1"
    run_step ci-go.yaml "Exec govulncheck (save artifacts)"
    [ "$status" -eq 1 ]
}

@test "ci-security dependency review detection fails when the API gives no clear answer" {
    local message
    export BASE_SHA=abc
    for message in "gh: Server Error (HTTP 502)" "gh: API rate limit exceeded (HTTP 403)"; do
        mock_command gh "echo '${message}' >&2; exit 1"
        run_step ci-security.yaml "Detect Dependency Review Support"
        [ "$status" -eq 1 ]
        [ ! -s "${GITHUB_OUTPUT}" ]
    done
}

@test "ci-security dependency review detection reads the compare API" {
    local code
    export BASE_SHA=abc
    mock_command gh "[[ \$2 == repos/owner/repo/dependency-graph/compare/abc...abc ]] && echo '[]'"
    run_step ci-security.yaml "Detect Dependency Review Support"
    [ "$status" -eq 0 ]
    [ "$(cat "${GITHUB_OUTPUT}")" = "supported=true" ]
    for code in 403 404; do
        : > "${GITHUB_OUTPUT}"
        mock_command gh "echo 'gh: Forbidden (HTTP ${code})' >&2; exit 1"
        run_step ci-security.yaml "Detect Dependency Review Support"
        [ "$status" -eq 0 ]
        [ "$(cat "${GITHUB_OUTPUT}")" = "supported=false" ]
        [[ ${output} == *"::warning title=Dependency review skipped"* ]]
    done
}

@test "ci-shell-script file list covers dot directories, one path per line, without excluded paths" {
    cd "${BATS_TEST_TMPDIR}/work"
    git init -q
    mkdir -p .github/lib .agents a
    touch .github/lib/x.sh .agents/y.sh a/z.bats top.sh untracked.sh
    git add .github .agents a top.sh
    cd "${BATS_TEST_DIRNAME}"

    SCRIPT_PATH="" run_step ci-shell-script.yaml "Setup Expand file list"
    [ "$status" -eq 0 ]
    [ "$(grep -c '\.\(sh\|bats\)$' "${GITHUB_OUTPUT}")" -eq 4 ]
    grep -Fx '.github/lib/x.sh' "${GITHUB_OUTPUT}"

    : > "${GITHUB_OUTPUT}"
    SCRIPT_PATH="**/*.sh, !.agents/**" run_step ci-shell-script.yaml "Setup Expand file list"
    [ "$status" -eq 0 ]
    grep -Fx 'no_files=false' "${GITHUB_OUTPUT}"
    [ "$(grep '\.sh$' "${GITHUB_OUTPUT}" | sort | paste -sd,)" = ".github/lib/x.sh,top.sh" ]

    # Only an exclusion, or only blanks: the default globs still apply, never every tracked file
    echo x > "${BATS_TEST_TMPDIR}/work/readme.md"
    git -C "${BATS_TEST_TMPDIR}/work" add readme.md
    for path in '!.agents/**' ' , '; do
        : > "${GITHUB_OUTPUT}"
        SCRIPT_PATH="${path}" run_step ci-shell-script.yaml "Setup Expand file list"
        [ "$status" -eq 0 ]
        grep -Fx 'a/z.bats' "${GITHUB_OUTPUT}"
        ! grep -F 'readme.md' "${GITHUB_OUTPUT}" || return 1
    done

    : > "${GITHUB_OUTPUT}"
    SCRIPT_PATH="none/*.sh" run_step ci-shell-script.yaml "Setup Expand file list"
    [ "$status" -eq 0 ]
    grep -Fx 'no_files=true' "${GITHUB_OUTPUT}"
}
