#!/usr/bin/env bats
# shellcheck disable=SC2034

# Tests for .apm/packages/github-actions/.apm/skills/github-actions-validation/scripts/validate.sh
#
# Use cases:
# - --help lists the shared option set including --changed-only
# - unknown options (for example --fix, which has no fixer here) exit non-zero
# - a missing path or a non-YAML file is rejected
# - several files and directories scope the ORD-01 target list
# - --changed-only keeps only YAML files with uncommitted git changes, narrowed by paths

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
