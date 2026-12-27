#!/usr/bin/env bats
# shellcheck disable=SC2034

# Tests for .apm/packages/github-actions/.apm/skills/github-actions-validation/scripts/validate.sh
#
# Use cases:
# - --help lists the shared option set including --changed-only
# - unknown options (for example --fix, which has no fixer here) exit non-zero
# - a missing path or a non-YAML file is rejected
# - several files and directories scope the ORD-01 target list
# - --changed-only keeps only YAML files with uncommitted git changes, narrowed by paths, non-ASCII names included
# - --quiet combined with --verbose is rejected
# - the zizmor online-audit fallback logs a WARN without --verbose, and only on connectivity failures
# - every run ends with the VALIDATION_RESULT block: PASS, fail-fast FAIL then SKIP, fallback WARN, changed-only no-op, missing tool

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    SCRIPT="$(bats_workspace_root)/.apm/packages/github-actions/.apm/skills/github-actions-validation/scripts/validate.sh"
    REPO="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${REPO}/.github/workflows" "${REPO}/.github/actions/foo" "${REPO}/other"
    git -C "${REPO}" init -q
    git -C "${REPO}" config user.email t@example.com
    git -C "${REPO}" config user.name t
    : > "${REPO}/.github/workflows/a.yml"
    : > "${REPO}/.github/workflows/b.yaml"
    : > "${REPO}/.github/actions/foo/action.yml"
    : > "${REPO}/other/c.yml"
    git -C "${REPO}" add -A
    git -C "${REPO}" commit -q -m init
    # shellcheck disable=SC1090
    source "${SCRIPT}"
}

teardown() {
    rm -rf "${REPO}"
}

@test "--changed-only keeps a workflow file with a non-ASCII name" {
    cd "${REPO}"
    git config core.quotePath true
    : > .github/workflows/日本.yml
    : > .github/workflows/変更.yml
    git add .github/workflows/変更.yml
    CHANGED_ONLY=true PATH_ARGS=()
    local -a out=()
    collect_yaml_map_order_targets out
    [ "${#out[@]}" -eq 2 ]
    [[ ${out[*]} == *"/.github/workflows/日本.yml"* ]]
    [[ ${out[*]} == *"/.github/workflows/変更.yml"* ]]
}

@test "--changed-only keeps modified and untracked workflow files only" {
    cd "${REPO}"
    echo "x: 1" >> .github/workflows/a.yml
    : > .github/workflows/new.yml
    : > other/untracked.yml
    CHANGED_ONLY=true PATH_ARGS=()
    local -a out=()
    collect_yaml_map_order_targets out
    [ "${#out[@]}" -eq 2 ]
    [[ ${out[*]} == *"/.github/workflows/a.yml"* ]]
    [[ ${out[*]} == *"/.github/workflows/new.yml"* ]]
}

@test "--changed-only with paths narrows to changed YAML under them" {
    cd "${REPO}"
    echo "x: 1" >> .github/workflows/a.yml
    echo "x: 1" >> other/c.yml
    CHANGED_ONLY=true PATH_ARGS=("${REPO}/other")
    local -a out=()
    collect_yaml_map_order_targets out
    [ "${#out[@]}" -eq 1 ]
    [[ ${out[0]} == "${REPO}/other/c.yml" ]]
}

@test "--changed-only yields no targets on a clean tree" {
    cd "${REPO}"
    CHANGED_ONLY=true PATH_ARGS=()
    local -a out=()
    collect_yaml_map_order_targets out
    [ "${#out[@]}" -eq 0 ]
}

@test "--help lists --changed-only" {
    run bash "${SCRIPT}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"--changed-only"* ]]
    [[ $output == *"[paths or globs]"* ]]
}

@test "multiple paths scope the target list to every YAML under them" {
    cd "${REPO}"
    parse_arguments "${REPO}/other" ".github/workflows/a.yml"
    local -a out=()
    collect_yaml_map_order_targets out
    [ "${#out[@]}" -eq 2 ]
    [[ ${out[*]} == *"/other/c.yml"* ]]
    [[ ${out[*]} == *"/.github/workflows/a.yml"* ]]
}

@test "non-YAML file path is rejected" {
    : > "${BATS_TEST_TMPDIR}/note.txt"
    run bash "${SCRIPT}" "${BATS_TEST_TMPDIR}/note.txt"
    [ "$status" -ne 0 ]
    [[ $output == *"not a directory or YAML file"* ]]
}

@test "nonexistent path is rejected" {
    run bash "${SCRIPT}" "${BATS_TEST_TMPDIR}/missing"
    [ "$status" -ne 0 ]
    [[ $output == *"Path does not exist"* ]]
}

@test "unknown option --fix exits non-zero" {
    run bash "${SCRIPT}" --fix
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option: --fix"* ]]
}

@test "--quiet combined with --verbose is rejected" {
    run bash "${SCRIPT}" -q -v
    [ "$status" -ne 0 ]
    [[ $output == *"--quiet and --verbose cannot be combined"* ]]
}

@test "zizmor offline fallback warns even with --quiet and not on success" {
    local bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${bin}"
    cat > "${bin}/zizmor" << 'SHIM'
#!/bin/bash
[[ $1 == --no-online-audits || ${MOCK_ONLINE:-} == 1 ]] && exit 0
echo "fatal: no audit was performed"
echo "request error while accessing GitHub API"
exit 1
SHIM
    chmod +x "${bin}/zizmor"
    unset ZIZMOR_OFFLINE ZIZMOR_NO_ONLINE_AUDITS
    cd "${REPO}"
    PATH="${bin}:${PATH}" QUIET=true VERBOSE=false run validate_zizmor
    [ "$status" -eq 0 ]
    [[ $output == *"[WARN] zizmor online audits unavailable"* ]]
    MOCK_ONLINE=1 PATH="${bin}:${PATH}" run validate_zizmor
    [ "$status" -eq 0 ]
    [[ $output != *"[WARN]"* ]]
}

# mock_scanners: PASS shims for the three scanners; MOCK_FAIL names the one that fails
mock_scanners() {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    local tool
    for tool in actionlint ghalint zizmor; do
        cat > "${MOCK_BIN}/${tool}" << 'SHIM'
#!/bin/bash
[[ ${MOCK_FAIL:-} != "${0##*/}" ]]
SHIM
        chmod +x "${MOCK_BIN}/${tool}"
    done
    printf 'on: push\n' > "${REPO}/.github/workflows/a.yml"
    printf 'on: push\n' > "${REPO}/.github/workflows/b.yaml"
    printf 'name: x\n' > "${REPO}/.github/actions/foo/action.yml"
    git -C "${REPO}" commit -q -am content
    unset ZIZMOR_OFFLINE ZIZMOR_NO_ONLINE_AUDITS
    cd "${REPO}" || return 1
}

@test "result block is all PASS on success, also with --quiet" {
    mock_scanners
    PATH="${MOCK_BIN}:${PATH}" run bash "${SCRIPT}" -q
    [ "$status" -eq 0 ]
    [[ $output == "VALIDATION_RESULT tool=github-actions status=PASS"* ]]
    [[ $output == *"name=yaml_map_order status=PASS"*"name=actionlint status=PASS"*"name=ghalint status=PASS"*"name=zizmor status=PASS"* ]]
}

@test "result block marks the failed first check and SKIPs the rest" {
    mock_scanners
    printf 'on: push\nenv:\n  B: 1\n  A: 2\n' > .github/workflows/a.yml
    PATH="${MOCK_BIN}:${PATH}" run bash "${SCRIPT}" -q
    [ "$status" -ne 0 ]
    [[ $output == *"VALIDATION_RESULT tool=github-actions status=FAIL"* ]]
    [[ $output == *"name=yaml_map_order status=FAIL"*'name=actionlint status=SKIP detail="not run"'*'name=zizmor status=SKIP detail="not run"'* ]]
}

@test "result block marks a failed middle check between PASS and SKIP" {
    mock_scanners
    MOCK_FAIL=actionlint PATH="${MOCK_BIN}:${PATH}" run bash "${SCRIPT}" -q
    [ "$status" -ne 0 ]
    [[ $output == *"name=yaml_map_order status=PASS"*"name=actionlint status=FAIL"*"name=ghalint status=SKIP"*"name=zizmor status=SKIP"* ]]
}

@test "result block reports SKIP for ORD-01 when --changed-only finds nothing" {
    mock_scanners
    PATH="${MOCK_BIN}:${PATH}" run bash "${SCRIPT}" -q --changed-only
    [ "$status" -eq 0 ]
    [[ $output == *'name=yaml_map_order status=SKIP detail="no changed YAML files"'*"name=zizmor status=PASS"* ]]
}

@test "result block reports WARN after the zizmor fallback" {
    mock_scanners
    cat > "${MOCK_BIN}/zizmor" << 'SHIM'
#!/bin/bash
[[ $1 == --no-online-audits ]] && exit 0
echo "fatal: no audit was performed"
echo "request error while accessing GitHub API"
exit 1
SHIM
    PATH="${MOCK_BIN}:${PATH}" run bash "${SCRIPT}" -q
    [ "$status" -eq 0 ]
    [[ $output == *"status=PASS"*"name=zizmor status=WARN"* ]]
}

@test "result block is FAIL when a required tool is missing" {
    mock_scanners
    rm "${MOCK_BIN}/ghalint"
    PATH="${MOCK_BIN}:/usr/bin:/bin" run bash -c "command -v ghalint"
    [ "$status" -ne 0 ] || skip "ghalint is installed in a system directory"
    PATH="${MOCK_BIN}:/usr/bin:/bin" run bash "${SCRIPT}" -q
    [ "$status" -ne 0 ]
    [[ $output == *"VALIDATION_RESULT tool=github-actions status=FAIL"* ]]
    [[ $output == *'name=ghalint status=FAIL detail="ghalint not installed"'* ]]
}
