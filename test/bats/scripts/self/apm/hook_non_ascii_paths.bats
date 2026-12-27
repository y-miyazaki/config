#!/usr/bin/env bats

# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/actionlint.sh
# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/betterleaks.sh
# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/ghalint.sh
# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/markdown_link_check.sh
# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/markdownlint_cli2.sh
# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/prettier.sh
# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/review_gate.sh
# Tests for .apm/packages/common-hooks-*/.apm/hooks/scripts/zizmor.sh
# Tests for .apm/packages/go-hooks-*/.apm/hooks/scripts/go_test.sh
# Tests for .apm/packages/go-hooks-*/.apm/hooks/scripts/golangci_lint.sh
# Tests for .apm/packages/python-hooks-*/.apm/hooks/scripts/pytest.sh
# Tests for .apm/packages/python-hooks-*/.apm/hooks/scripts/ruff_check.sh
# Tests for .apm/packages/python-hooks-*/.apm/hooks/scripts/ruff_format.sh
# Tests for .apm/packages/shell-script-hooks-*/.apm/hooks/scripts/shellcheck.sh
# Tests for .apm/packages/shell-script-hooks-*/.apm/hooks/scripts/shfmt.sh
# Tests for .apm/packages/terraform-hooks-*/.apm/hooks/scripts/tflint.sh
#
# Use cases:
# - every hook sees a changed file whose path is not ASCII, whether it is staged, unstaged or untracked
# - every agent package ships the same hook script

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

# package, script, tool (- = none), changed file, text the block reason must contain
HOOKS='common actionlint actionlint .github/workflows/日本.yaml .github/workflows/日本.yaml
common betterleaks betterleaks 日本/メモ.txt 日本/メモ.txt
common ghalint ghalint .github/workflows/日本.yaml ghalint
common markdown_link_check markdown-link-check 日本/メモ.md 日本/メモ.md
common markdownlint_cli2 markdownlint-cli2 日本/メモ.md 日本/メモ.md
common prettier prettier 日本/メモ.md 日本/メモ.md
common review_gate - 日本/メモ.txt 日本/メモ.txt
common zizmor zizmor .github/workflows/日本.yaml zizmor
go go_test go 日本/a.go 日本
go golangci_lint golangci-lint 日本/a.go 日本
python pytest pytest 日本/a.py pytest
python ruff_check ruff 日本/a.py 日本/a.py
python ruff_format ruff 日本/a.py 日本/a.py
shell-script shellcheck shellcheck 日本/a.sh 日本/a.sh
shell-script shfmt shfmt 日本/a.sh 日本/a.sh
terraform tflint tflint 日本/a.tf 日本'

setup() {
    ROOT="$(bats_workspace_root)"
    PACKAGES="${ROOT}/.apm/packages"
    export TMPDIR="${BATS_TEST_TMPDIR}/state-tmp"
    mkdir -p "${TMPDIR}" "${BATS_TEST_TMPDIR}/bin"
    unset HOOK_BLOCK_LIMIT GO_TEST_PAIRING

    # Tool stub: prints its arguments and the files below any directory argument, then fails
    cat > "${BATS_TEST_TMPDIR}/stub" << 'STUB'
#!/bin/bash
if [[ ${0##*/} == go && $1 == list ]]; then
    printf '%s\n' "${@: -1}"
    exit 0
fi
echo "x.md:1 error MD000 ERROR: ${0##*/} $*"
for arg in "$@"; do
    [[ -d $arg ]] && find "$arg" -type f
done
exit 1
STUB
    chmod +x "${BATS_TEST_TMPDIR}/stub"
}

# Run every hook against one changed file with a non-ASCII path; $1 staged | unstaged | untracked
check_hooks() {
    local state="$1" package script tool file expected repo stop_json failed=""
    while read -r package script tool file expected; do
        repo="${BATS_TEST_TMPDIR}/${script}"
        stop_json="{\"hook_event_name\":\"Stop\",\"stop_hook_active\":false,\"session_id\":\"${script}\"}"
        bats_git_fresh_repo "${repo}"
        git -C "${repo}" config core.quotePath true
        mkdir -p "${repo}/$(dirname "${file}")"
        printf 'module example.com/m\n' > "${repo}/go.mod"
        [[ ${state} != unstaged ]] || printf 'old\n' > "${repo}/${file}"
        bats_git_commit "${repo}" init
        printf 'package a\n' > "${repo}/${file}"
        [[ ${state} != staged ]] || git -C "${repo}" add -- "${file}"
        [[ ${tool} == - ]] || cp "${BATS_TEST_TMPDIR}/stub" "${BATS_TEST_TMPDIR}/bin/${tool}"

        run bash -c "cd '${repo}' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH bash '${PACKAGES}/${package}-hooks-claude/.apm/hooks/scripts/${script}.sh' <<< '${stop_json}'"
        [[ ${output} == *'"decision": "block"'* && ${output} == *"${expected}"* ]] || failed+="${script}: ${output}"$'\n'
    done <<< "${HOOKS}"
    printf '%s' "${failed}"
    [ -z "${failed}" ]
}

@test "every agent package ships the same hook script" {
    local package script agent _
    while read -r package script _; do
        for agent in copilot cursor; do
            cmp "${PACKAGES}/${package}-hooks-claude/.apm/hooks/scripts/${script}.sh" "${PACKAGES}/${package}-hooks-${agent}/.apm/hooks/scripts/${script}.sh"
        done
    done <<< "${HOOKS}"
}

@test "every hook sees a staged file with a non-ASCII path" {
    check_hooks staged
}

@test "every hook sees an unstaged file with a non-ASCII path" {
    check_hooks unstaged
}

@test "every hook sees an untracked file with a non-ASCII path" {
    check_hooks untracked
}
