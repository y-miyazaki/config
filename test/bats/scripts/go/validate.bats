#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/go/validate.sh
#
# Use cases:
# - --changed-only reports a missing golangci-lint even when no go file changed
# - without --changed-only a missing golangci-lint is still reported
# - determine_target_pattern fails for a missing directory instead of validating the whole repository
# - determine_target_pattern fails for a scoped directory without Go files
# - determine_target_pattern does not prefix ./ to an absolute directory
# - determine_target_pattern keeps ./... and accepts a scoped directory that contains Go files
# - determine_changed_patterns emits one package pattern per directory with changed .go files, grouped by module
# - determine_changed_patterns honors the scope directory, skips testdata and files without a go.mod
# - determine_changed_patterns emits the module pattern ./... when go.mod or go.sum changed
# - determine_changed_patterns keeps dot-prefixed directories when the module root is .
# - run_changed_modules checks only packages with applicable go files and merges to ./... for a whole-module pattern
# - run_changed_modules skips a module without applicable go files
# - run_changed_modules does not attribute a coverage warning to a later module whose coverage run failed
# - run_changed_modules totals lint and test failures and keeps the lowest coverage across modules
# - run_changed_modules checks the unfiltered patterns when go list fails
# - determine_changed_patterns selects a surviving package for a removed file and the whole module for a removed package
# - run_go_build skips packages with only test files when CHANGED_ONLY is true
# - run_go_build builds the unfiltered patterns and fails when go list fails
# - --changed-only exits 0 without checking when no .go file changed
# - show_usage documents the repeatable path argument and --quiet
# - -q combined with -v is rejected
# - determine_path_patterns maps directories and .go files to per-module patterns
# - determine_path_patterns treats . and ./... as the whole module and ignores a trailing slash
# - determine_path_patterns fails for a path outside the current directory (absolute or ..) or without a go.mod
# - several paths are validated through one pattern per module
# - a missing path or a non-Go file is rejected and an unknown option exits non-zero
# - --quiet drops section banners and keeps the final result
# - govulncheck is reported as SKIP when not installed, PASS when it runs clean
# - go mod tidy is reported as PASS, FAIL or SKIP
# - run_coverage_tests reads the coverage from the total line only
# - several paths stop the run when one has no go.mod above it

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

# shellcheck disable=SC1091
source "$(bats_support_dir)/shell_tool_mock.bash"

VALIDATE_SCRIPT="$(bats_workspace_root)/scripts/go/validate.sh"

setup() {
    WORK_DIR="${BATS_TEST_TMPDIR}/work"
    mkdir -p "${WORK_DIR}/empty" "${WORK_DIR}/pkg dir"
    echo 'package x' > "${WORK_DIR}/pkg dir/a.go"
    echo 'package root' > "${WORK_DIR}/root.go"
}

teardown() {
    mock_shell_tool_teardown
}

@test "--changed-only exits 0 without checking when no go file changed" {
    # The script requires go and golangci-lint up front; mock them so the result does not depend on the machine
    mock_shell_tool_setup
    mock_tool_write go <<< $'#!/usr/bin/env bash\nexit 0'
    mock_tool_write golangci-lint <<< $'#!/usr/bin/env bash\nexit 0'
    bats_git_fresh_repo "${WORK_DIR}/repo"
    echo 'x' > "${WORK_DIR}/repo/readme.md"
    bats_git_commit "${WORK_DIR}/repo" init
    run bash -c "cd '${WORK_DIR}/repo' && '${VALIDATE_SCRIPT}' --changed-only"
    [ "$status" -eq 0 ]
    [[ $output != *"Running go build"* ]]
    [[ $output == *"VALIDATION_RESULT tool=go status=PASS"* ]]
}

@test "--changed-only reports a missing golangci-lint even when no go file changed" {
    bats_git_fresh_repo "${WORK_DIR}/repo"
    echo 'x' > "${WORK_DIR}/repo/readme.md"
    bats_git_commit "${WORK_DIR}/repo" init
    # A system-only PATH models a CI runner without golangci-lint; git and bash must still resolve
    run env PATH=/usr/bin:/bin bash -c "command -v golangci-lint"
    if [[ $status -eq 0 ]]; then
        skip "golangci-lint is installed in a system directory"
    fi
    local tool
    for tool in git bash date; do
        run env PATH=/usr/bin:/bin bash -c "command -v ${tool}"
        [ "$status" -eq 0 ]
    done
    run env PATH=/usr/bin:/bin bash -c "cd '${WORK_DIR}/repo' && '${VALIDATE_SCRIPT}' --changed-only"
    [ "$status" -ne 0 ]
    [[ $output == *"Missing required tools"*"golangci-lint"* ]]
}

@test "without --changed-only a missing golangci-lint is still reported" {
    run env PATH=/usr/bin:/bin bash -c "command -v golangci-lint"
    if [[ $status -eq 0 ]]; then
        skip "golangci-lint is installed in a system directory"
    fi
    run env PATH=/usr/bin:/bin bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}'"
    [ "$status" -ne 0 ]
    [[ $output == *"Missing required tools"*"golangci-lint"* ]]
}

@test "determine_changed_patterns emits one package pattern per directory with changed go files, grouped by module" {
    local repo="${WORK_DIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/cmd/a" "${repo}/pkg dir" "${repo}/other" "${repo}/nested/sub"
    echo 'module m' > "${repo}/go.mod"
    echo 'module n' > "${repo}/nested/go.mod"
    echo 'package a' > "${repo}/cmd/a/a.go"
    echo 'package a' > "${repo}/cmd/a/b.go"
    echo 'package x' > "${repo}/pkg dir/x.go"
    echo 'package r' > "${repo}/root.go"
    echo 'package o' > "${repo}/other/o.go"
    echo 'package s' > "${repo}/nested/sub/s.go"
    echo 'package n' > "${repo}/nested/n.go"
    bats_git_commit "${repo}" init
    for f in cmd/a/a.go cmd/a/b.go "pkg dir/x.go" root.go nested/sub/s.go nested/n.go; do echo '// c' >> "${repo}/${f}"; done
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_changed_patterns"
    [ "$status" -eq 0 ]
    [ "$output" = $'.\t.\n.\t./cmd/a\n.\t./pkg dir\nnested\t.\nnested\t./sub' ]
}

@test "determine_changed_patterns emits the module pattern ./... when go.mod or go.sum changed" {
    local repo="${WORK_DIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/mod/sub"
    echo 'module m' > "${repo}/go.mod"
    echo 'module n' > "${repo}/mod/go.mod"
    echo 'package s' > "${repo}/mod/sub/s.go"
    bats_git_commit "${repo}" init
    echo '// c' >> "${repo}/mod/go.sum"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_changed_patterns"
    [ "$status" -eq 0 ]
    [ "$output" = $'mod\t./...' ]
}

@test "determine_changed_patterns honors the scope directory, skips testdata and files without a go.mod" {
    local repo="${WORK_DIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/cmd/a" "${repo}/cmd/testdata" "${repo}/other" "${repo}/nomod"
    echo 'module m' > "${repo}/go.mod"
    echo 'package a' > "${repo}/cmd/a/a.go"
    echo 'package t' > "${repo}/cmd/testdata/t.go"
    echo 'package o' > "${repo}/other/o.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_changed_patterns ./cmd"
    [ "$status" -eq 0 ]
    [ "$output" = $'.\t./cmd/a' ]

    rm "${repo}/go.mod"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_changed_patterns 2>/dev/null"
    [ -z "$output" ]
}

@test "determine_changed_patterns keeps dot-prefixed directories when the module root is ." {
    local repo="${WORK_DIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/.github/tool"
    echo 'module m' > "${repo}/go.mod"
    bats_git_commit "${repo}" init
    echo 'package t' > "${repo}/.github/tool/t.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_changed_patterns"
    [ "$status" -eq 0 ]
    [ "$output" = $'.\t./.github/tool' ]
}

@test "determine_changed_patterns selects a surviving package for a removed file and the whole module for a removed package" {
    local repo="${WORK_DIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/keep" "${repo}/gone"
    echo 'module m' > "${repo}/go.mod"
    echo 'package k' > "${repo}/keep/k.go"
    echo 'package k' > "${repo}/keep/k_test.go"
    echo 'package g' > "${repo}/gone/g.go"
    bats_git_commit "${repo}" init
    rm "${repo}/keep/k.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_changed_patterns"
    [ "$status" -eq 0 ]
    [ "$output" = $'.\t./keep' ]
    rm -r "${repo}/gone"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_changed_patterns"
    [ "$output" = $'.\t./...\n.\t./keep' ]
}

@test "determine_target_pattern fails for a missing directory instead of validating the whole repository" {
    run bash -c "cd '${WORK_DIR}' && source '${VALIDATE_SCRIPT}' && determine_target_pattern missing"
    [ "$status" -ne 0 ]
    [[ $output == *"Directory not found: missing"* ]]
}

@test "determine_target_pattern fails for a scoped directory without Go files" {
    run bash -c "cd '${WORK_DIR}' && source '${VALIDATE_SCRIPT}' && determine_target_pattern empty"
    [ "$status" -ne 0 ]
    [[ $output == *"No Go files found in empty"* ]]
}

@test "determine_target_pattern keeps ./... and accepts a scoped directory that contains Go files" {
    run bash -c "cd '${WORK_DIR}' && source '${VALIDATE_SCRIPT}' && determine_target_pattern './...'"
    [ "$status" -eq 0 ]
    [ "$output" = "./..." ]

    run bash -c "cd '${WORK_DIR}' && source '${VALIDATE_SCRIPT}' && determine_target_pattern 'pkg dir'"
    [ "$status" -eq 0 ]
    [ "$output" = "./pkg dir/..." ]
}

@test "run_changed_modules checks only packages with applicable go files and merges to ./... for a whole-module pattern" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a" "${repo}/ign" "${repo}/only_test" "${repo}/nested/b"
    printf 'module m\n\ngo 1.21\n' > "${repo}/go.mod"
    printf 'module n\n\ngo 1.21\n' > "${repo}/nested/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    printf '//go:build ignore\n\npackage ign\n' > "${repo}/ign/i.go"
    printf 'package ot\n' > "${repo}/only_test/o_test.go"
    printf 'package b\n' > "${repo}/nested/b/b.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && run_checks() { echo \"RUN \$PWD :: \${TARGET_PATTERNS[*]}\"; } && run_changed_modules \$'.\t./a' \$'.\t./ign' \$'.\t./only_test' \$'nested\t./...'"
    [ "$status" -eq 0 ]
    [[ $output == *"RUN ${repo} :: ./a ./only_test"* ]]
    [[ $output == *"RUN ${repo}/nested :: ./..."* ]]
    [[ $output != *"ign"* ]]
}

@test "run_changed_modules checks the unfiltered patterns when go list fails" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a"
    printf 'this is not a go.mod\n' > "${repo}/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && run_checks() { echo \"RUN \${TARGET_PATTERNS[*]}\"; } && run_changed_modules \$'.\t./a'"
    [ "$status" -eq 0 ]
    [[ $output == *"RUN ./a"* ]]
}

@test "run_changed_modules does not attribute a coverage warning to a later module whose coverage run failed" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a" "${repo}/nested/b"
    printf 'module m\n\ngo 1.21\n' > "${repo}/go.mod"
    printf 'module n\n\ngo 1.21\n' > "${repo}/nested/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    printf 'package b\n' > "${repo}/nested/b/b.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && n=0 && run_checks() { n=\$((n+1)); if [ \$n = 1 ]; then COVERAGE_PERCENT=50; COVERAGE_FAILED=1; fi; } && run_changed_modules \$'.\t./a' \$'nested\t./b' && echo \"C=[\$COVERAGE_PERCENT] F=\$COVERAGE_FAILED\""
    [ "$status" -eq 0 ]
    [[ $output == *"C=[50] F=1"* ]]
}

@test "run_changed_modules skips a module without applicable go files" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/ign"
    printf 'module m\n\ngo 1.21\n' > "${repo}/go.mod"
    printf '//go:build ignore\n\npackage ign\n' > "${repo}/ign/i.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && run_checks() { echo RAN; } && run_changed_modules \$'.\t./ign'"
    [ "$status" -eq 0 ]
    [[ $output != *"RAN"* ]]
}

@test "run_changed_modules totals lint and test failures and keeps the lowest coverage across modules" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a" "${repo}/nested/b"
    printf 'module m\n\ngo 1.21\n' > "${repo}/go.mod"
    printf 'module n\n\ngo 1.21\n' > "${repo}/nested/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    printf 'package b\n' > "${repo}/nested/b/b.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && n=0 && run_checks() { n=\$((n+1)); if [ \$n = 1 ]; then LINT_ISSUES_COUNT=2; TEST_FAIL_COUNT=3; COVERAGE_PERCENT=50; COVERAGE_FAILED=1; else LINT_ISSUES_COUNT=1; TEST_FAIL_COUNT=0; COVERAGE_PERCENT=95; fi; } && run_changed_modules \$'.\t./a' \$'nested\t./b' && echo \"L=\$LINT_ISSUES_COUNT T=\$TEST_FAIL_COUNT C=\$COVERAGE_PERCENT\""
    [ "$status" -eq 0 ]
    [[ $output == *"L=3 T=3 C=50"* ]]
}

@test "run_go_build builds the unfiltered patterns and fails when go list fails" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a"
    printf 'this is not a go.mod\n' > "${repo}/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && CHANGED_ONLY=true && TARGET_PATTERNS=(./a) && run_go_build 2>/dev/null; echo \"FAILED=\$GO_BUILD_FAILED\""
    [[ $output == *"FAILED=1"* ]]
}

@test "run_go_build skips packages with only test files when CHANGED_ONLY is true" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/onlytest" "${repo}/real"
    printf 'module m\n\ngo 1.21\n' > "${repo}/go.mod"
    printf 'package onlytest\n' > "${repo}/onlytest/a_test.go"
    printf 'package real\n' > "${repo}/real/r.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && CHANGED_ONLY=true && TARGET_PATTERNS=(./onlytest) && run_go_build && [ \"\$GO_BUILD_FAILED\" = 0 ]"
    [ "$status" -eq 0 ]
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && CHANGED_ONLY=true && TARGET_PATTERNS=(./onlytest ./real) && run_go_build && [ \"\$GO_BUILD_FAILED\" = 0 ]"
    [ "$status" -eq 0 ]
}

@test "show_usage documents the repeatable path argument and --quiet" {
    run bash "${VALIDATE_SCRIPT}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"[options] [path ...]"* ]]
    [[ $output == *"-q, --quiet"* ]]
}

@test "determine_target_pattern does not prefix ./ to an absolute directory" {
    run bash -c "cd '${WORK_DIR}' && source '${VALIDATE_SCRIPT}' && determine_target_pattern '${WORK_DIR}/pkg dir'"
    [ "$status" -eq 0 ]
    [ "$output" = "${WORK_DIR}/pkg dir/..." ]
}

@test "--quiet drops section banners and keeps the final result" {
    mock_shell_tool_setup
    mock_tool_write go <<< $'#!/usr/bin/env bash\nexit 0'
    mock_tool_write golangci-lint <<< $'#!/usr/bin/env bash\nexit 0'
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a"
    printf 'module m\n\ngo 1.21\n' > "${repo}/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    local stub="run_changed_modules() { CHECKED_MODULES=1; echo_section BANNER; }"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && ${stub} && main ./a ./a/a.go"
    [[ $output == *"Starting Go code quality checks"* ]]
    [[ $output == *"BANNER"* ]]
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && ${stub} && main -q ./a ./a/a.go"
    [[ $output != *"Starting Go code quality checks"* ]]
    [[ $output != *"BANNER"* ]]
    [[ $output == *"VALIDATION_RESULT tool=go"* ]]
}

@test "a missing path or a non-Go file is rejected and an unknown option exits non-zero" {
    run bash "${VALIDATE_SCRIPT}" "${WORK_DIR}/missing"
    [ "$status" -ne 0 ]
    [[ $output == *"Target path does not exist"* ]]
    run bash "${VALIDATE_SCRIPT}" "${WORK_DIR}/pkg dir" "${WORK_DIR}/missing"
    [ "$status" -ne 0 ]
    [[ $output == *"Target path does not exist"* ]]
    echo x > "${WORK_DIR}/notes.txt"
    run bash "${VALIDATE_SCRIPT}" "${WORK_DIR}/notes.txt"
    [ "$status" -ne 0 ]
    [[ $output == *"not a directory or .go file"* ]]
    run bash "${VALIDATE_SCRIPT}" --no-such-option
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option"* ]]
}

@test "determine_path_patterns fails for a path outside the current directory or without a go.mod" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a"
    printf 'package a\n' > "${repo}/a/a.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_path_patterns '${WORK_DIR}/pkg dir'"
    [ "$status" -ne 0 ]
    [[ $output == *"outside the current directory"* ]]
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_path_patterns ../other a/../../x"
    [ "$status" -ne 0 ]
    [[ $output == *"outside the current directory"* ]]
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_path_patterns a"
    [ "$status" -ne 0 ]
    [[ $output == *"No go.mod found above"* ]]
}

@test "determine_path_patterns maps directories and .go files to per-module patterns" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/cmd/a" "${repo}/nested/sub"
    printf 'module m\n' > "${repo}/go.mod"
    printf 'module n\n' > "${repo}/nested/go.mod"
    printf 'package a\n' > "${repo}/cmd/a/a.go"
    printf 'package s\n' > "${repo}/nested/sub/s.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_path_patterns cmd/a nested/sub/s.go nested '${repo}/cmd/a/a.go'"
    [ "$status" -eq 0 ]
    [ "$output" = $'.\t./cmd/a\n.\t./cmd/a/...\nnested\t./...\nnested\t./sub' ]
}

@test "determine_path_patterns treats . and ./... as the whole module and ignores a trailing slash" {
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/cmd/a"
    printf 'module m\n' > "${repo}/go.mod"
    printf 'package a\n' > "${repo}/cmd/a/a.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_path_patterns . ./... ./"
    [ "$status" -eq 0 ]
    [ "$output" = $'.\t./...' ]
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && determine_path_patterns cmd/a/"
    [ "$output" = $'.\t./cmd/a/...' ]
}

@test "go mod tidy is reported as PASS, FAIL or SKIP" {
    local repo="${WORK_DIR}/tidy"
    mkdir -p "${repo}/sub"
    printf 'module m\n' > "${repo}/go.mod"
    printf 'package m\n' > "${repo}/m.go"
    printf 'package sub\n' > "${repo}/sub/s.go"
    mock_shell_tool_setup
    mock_tool_write golangci-lint <<< $'#!/usr/bin/env bash\nexit 0'
    mock_tool_write go << 'EOF'
#!/usr/bin/env bash
case "$*" in
    "help mod tidy") echo "usage: go mod tidy [-diff]" ;;
    "mod tidy"*) exit "${TIDY_RC:-0}" ;;
    "list "*) echo m ;;
esac
EOF
    run bash -c "cd '${repo}' && '${VALIDATE_SCRIPT}' --skip-tests"
    [[ $output == *"CHECK name=go_mod_tidy status=PASS"* ]]
    run bash -c "cd '${repo}' && TIDY_RC=1 '${VALIDATE_SCRIPT}' --skip-tests"
    [ "$status" -ne 0 ]
    [[ $output == *"CHECK name=go_mod_tidy status=FAIL"* ]]
    run bash -c "cd '${repo}' && '${VALIDATE_SCRIPT}' --skip-tests ./sub"
    [[ $output == *"CHECK name=go_mod_tidy status=SKIP"* ]]
}

@test "run_coverage_tests reads the coverage from the total line only" {
    mock_shell_tool_setup
    mock_tool_write go << 'EOF'
#!/usr/bin/env bash
[[ $1 == tool ]] || exit 0
printf 'm/total.go:1:\ttotalCount\t10.0%%\ntotal:\t(statements)\t85.5%%\n'
EOF
    run bash -c "source '${VALIDATE_SCRIPT}' && TARGET_PATTERNS=(./...) && run_coverage_tests && echo \"percent=[\${COVERAGE_PERCENT}]\""
    [ "$status" -eq 0 ]
    [[ $output == *"percent=[85.5]"* ]]
}

@test "several paths stop the run when one has no go.mod above it" {
    mock_shell_tool_setup
    mock_tool_write go <<< $'#!/usr/bin/env bash\nexit 0'
    mock_tool_write golangci-lint <<< $'#!/usr/bin/env bash\nexit 0'
    run bash -c "cd '${WORK_DIR}' && source '${VALIDATE_SCRIPT}' && run_changed_modules() { echo REACHED; } && main 'pkg dir' root.go"
    [ "$status" -ne 0 ]
    [[ $output == *"No go.mod found above"* && $output != *"REACHED"* ]]
}

@test "several paths are validated through one pattern per module" {
    mock_shell_tool_setup
    mock_tool_write go <<< $'#!/usr/bin/env bash\nexit 0'
    mock_tool_write golangci-lint <<< $'#!/usr/bin/env bash\nexit 0'
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a" "${repo}/nested/b"
    printf 'module m\n' > "${repo}/go.mod"
    printf 'module n\n' > "${repo}/nested/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    printf 'package b\n' > "${repo}/nested/b/b.go"
    run bash -c "cd '${repo}' && source '${VALIDATE_SCRIPT}' && run_changed_modules() { CHECKED_MODULES=1; printf 'LINE [%s]\n' \"\$@\"; } && main a nested/b"
    [ "$status" -eq 0 ]
    [[ $output == *$'LINE [.\t./a/...]'* ]]
    [[ $output == *$'LINE [nested\t./b/...]'* ]]
}

@test "-q combined with -v is rejected" {
    run bash "${VALIDATE_SCRIPT}" -q -v
    [ "$status" -ne 0 ]
    [[ $output == *"--quiet and --verbose cannot be combined"* ]]
}

@test "govulncheck result is SKIP when not installed and PASS when it runs clean" {
    mock_shell_tool_setup
    mock_tool_write go <<< $'#!/usr/bin/env bash\nexit 0'
    mock_tool_write golangci-lint <<< $'#!/usr/bin/env bash\nexit 0'
    local repo="${WORK_DIR}/repo"
    mkdir -p "${repo}/a"
    printf 'module m\n' > "${repo}/go.mod"
    printf 'package a\n' > "${repo}/a/a.go"
    local stub="run_changed_modules() { CHECKED_MODULES=1; run_security_checks; }"
    local script="cd '${repo}' && source '${VALIDATE_SCRIPT}' && ${stub} && main ./a ./a/a.go"
    local path="${SHELL_TOOL_MOCK_DIR}:/usr/bin:/bin"
    run env PATH="${path}" bash -c "command -v govulncheck"
    [ "$status" -ne 0 ] || skip "govulncheck is installed in a system directory"
    run env PATH="${path}" bash -c "${script}"
    [[ $output == *"govulncheck status=SKIP"*"not installed"* ]]
    mock_tool_write govulncheck <<< $'#!/usr/bin/env bash\nexit 0'
    run env PATH="${path}" bash -c "${script}"
    [[ $output == *"govulncheck status=PASS"* ]]
}
