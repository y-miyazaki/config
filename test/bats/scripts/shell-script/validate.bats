#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/shell-script/validate.sh

# Use cases:
# - parse_arguments ignores a missing tests path when tests are skipped
# - parse_arguments sets the shared flags and collects several paths
# - parse_arguments rejects an unknown option
# - run_bats_tests passes --jobs and a parallel runner when one is installed
# - parse_arguments --changed-only limits scripts and Bats suites to uncommitted git changes
# - parse_arguments --changed-only skips scripts and tests when nothing changed
# - parse_arguments --changed-only fails for a scope path that does not exist
# - find_changed_shell_scripts lists sh files and executable shell-shebang files only
# - find_changed_shell_scripts includes agent directories like a full run
# - parse_arguments --changed-only resolves changes from the workspace root when run from a subdirectory
# - find_paired_bats_tests emits only existing suites that mirror the given .sh paths
# - find_paired_bats_tests honors the BATS_MIRROR_ROOT override
# - run_bats_tests stays serial when BATS_JOBS=1
# - print_summary_overall_result prints success and failure outcomes
# - print_summary_statistics prints validation counters
# - record_script_validation_result updates pass counters
# - record_script_validation_result logs shellcheck failures only on failure
# - record_script_validation_result does not log generic failure for other errors
# - run_script_validation_steps records failure when auto_fix_function_doc_order fails
# - run_script_validation_steps returns validation flags for a minimal script
# - validate_function_docs skips when CHECK_FUNCTION_DOCS is false
# - validate_function_docs fails on missing/out-of-order sections when enabled
# - validate_function_docs passes a well-documented function when enabled
# - validate_script_accessible accepts readable files
# - validate_script_accessible rejects missing files
# - validate_script_accessible skips directories without counting failures
# - collect_bats_failures_from_tap records failing tests and summary
# - print_summary_bats_results reports incomplete bats runs
# - print_bats_output surfaces runner errors when exit is non-zero without failing tests
# - print_bats_output omits runner section when failing tests are recorded
# - print_summary_overall_result reports mixed script and bats failures
# - print_summary_overall_result reports incomplete bats when no failures recorded
# - parse_arguments fails for a script or --tests path that does not exist
# - parse_arguments accepts script and --tests paths that exist
# - validate_shebang --fix preserves the executable mode of the script
# - analyze_functions and check_complexity tolerate scripts without function definitions when VERBOSE is true
# - --quiet combined with --verbose is rejected

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/shell_tool_mock.bash"

setup() {
    mock_shell_tool_setup
    WORKSPACE_ROOT="$(bats_workspace_root)"
    export WORKSPACE_ROOT
    export VERBOSE=false
    export AUTO_FIX=false
    export CHECK_FUNCTION_DOCS=false
    TOTAL_SCRIPTS=0
    PASSED_SCRIPTS=0
    FAILED_SCRIPTS=0
    WARNINGS_COUNT=0
    PASSED_SCRIPTS_LIST=()
    FAILED_SCRIPTS_LIST=()
    WARNING_SCRIPTS_LIST=()
    BATS_FAILED_TESTS=()
    BATS_EXIT_CODE=0
    BATS_SUMMARY=""
    IS_SCOPED=false
    SEARCH_PATHS=()
    TEST_PATHS=()
    SKIP_SCRIPTS=false
    SKIP_TESTS=false

    bats_source_rel "scripts/shell-script/validate.sh"
    FIXTURE_DIR="${BATS_TEST_TMPDIR}/shell-script-validate"
    mkdir -p "${FIXTURE_DIR}"
}

teardown() {
    mock_shell_tool_teardown
}

@test "print_summary_overall_result prints failure when scripts failed" {
    FAILED_SCRIPTS=2
    BATS_FAILED_TESTS=()
    BATS_EXIT_CODE=0

    run print_summary_overall_result
    [ "$status" -eq 0 ]
    [[ $output == *"Validation failed: 2 script(s)"* ]]
}

@test "print_summary_overall_result prints success when all validations passed" {
    FAILED_SCRIPTS=0
    BATS_FAILED_TESTS=()
    BATS_EXIT_CODE=0
    WARNINGS_COUNT=0

    run print_summary_overall_result
    [ "$status" -eq 0 ]
    [[ $output == *"All scripts passed validation with no warnings"* ]]
}

@test "print_summary_statistics prints validation counters" {
    TOTAL_SCRIPTS=3
    PASSED_SCRIPTS=2
    FAILED_SCRIPTS=1
    WARNINGS_COUNT=0

    run print_summary_statistics
    [ "$status" -eq 0 ]
    [[ $output == *"Total scripts validated: 3"* ]]
    [[ $output == *"Scripts passed: 2"* ]]
    [[ $output == *"Scripts failed: 1"* ]]
}

@test "record_script_validation_result does not log generic failure for other validation errors" {
    FAILED_SCRIPTS=0
    FAILED_SCRIPTS_LIST=()
    local script="${FIXTURE_DIR}/doc-fail.sh"
    local log_file="${BATS_TEST_TMPDIR}/doc-fail.log"

    record_script_validation_result "${script}" "doc-fail.sh" "tmp/doc-fail.sh" false true 2> "${log_file}"

    [ "${FAILED_SCRIPTS}" -eq 1 ]
    [ "${#FAILED_SCRIPTS_LIST[@]}" -eq 1 ]
    [ ! -s "${log_file}" ]
}

@test "record_script_validation_result logs shellcheck failure only for shellcheck errors" {
    FAILED_SCRIPTS=0
    FAILED_SCRIPTS_LIST=()
    local script="${FIXTURE_DIR}/shellcheck-fail.sh"
    local log_file="${BATS_TEST_TMPDIR}/shellcheck-fail.log"

    record_script_validation_result "${script}" "shellcheck-fail.sh" "tmp/shellcheck-fail.sh" false false 2> "${log_file}"

    [ "${FAILED_SCRIPTS}" -eq 1 ]
    [ "${#FAILED_SCRIPTS_LIST[@]}" -eq 1 ]
    run grep -q "Shellcheck failed" "${log_file}"
    [ "$status" -eq 0 ]
    run grep -q "Validation failed" "${log_file}"
    [ "$status" -eq 1 ]
}

@test "record_script_validation_result updates pass counters" {
    PASSED_SCRIPTS=0
    PASSED_SCRIPTS_LIST=()
    local script="${FIXTURE_DIR}/passed.sh"

    record_script_validation_result "${script}" "passed.sh" "tmp/passed.sh" true true

    [ "${PASSED_SCRIPTS}" -eq 1 ]
    [ "${PASSED_SCRIPTS_LIST[0]}" = "tmp/passed.sh" ]
}

@test "run_script_validation_steps records failure when auto_fix_function_doc_order fails" {
    local script="${FIXTURE_DIR}/doc-fix-fail.sh"
    local validation_passed=true
    local shellcheck_passed=true

    cat > "${script}" << 'EOF'
#!/bin/bash
set -euo pipefail
echo ok
EOF
    chmod +x "${script}"

    auto_fix_function_doc_order() {
        return 1
    }

    run_script_validation_steps "${script}" validation_passed shellcheck_passed
    [ "${validation_passed}" = "false" ]
    [ "${shellcheck_passed}" = "true" ]
}

@test "run_script_validation_steps returns validation flags for a minimal script" {
    local script="${FIXTURE_DIR}/minimal.sh"
    local validation_passed=true
    local shellcheck_passed=true

    cat > "${script}" << 'EOF'
#!/bin/bash
set -euo pipefail
echo "ok"
EOF
    chmod +x "${script}"

    run_script_validation_steps "${script}" validation_passed shellcheck_passed
    [ "${validation_passed}" = "true" ]
    [ "${shellcheck_passed}" = "true" ]
}

@test "validate_script_accessible accepts readable files" {
    local script="${FIXTURE_DIR}/readable.sh"
    printf '%s\n# - parse_arguments selects the repository root when a path exists only relative to it\n' '#!/bin/bash' 'echo ok' > "${script}"
    chmod +r "${script}"

    run validate_script_accessible "${script}" "readable.sh" "tmp/readable.sh"
    [ "$status" -eq 0 ]
}

@test "validate_script_accessible rejects missing files" {
    FAILED_SCRIPTS=0
    FAILED_SCRIPTS_LIST=()

    validate_script_accessible "${FIXTURE_DIR}/missing.sh" "missing.sh" "tmp/missing.sh" || true
    [ "${FAILED_SCRIPTS}" -eq 1 ]
    [ "${#FAILED_SCRIPTS_LIST[@]}" -eq 1 ]
}

@test "validate_script_accessible skips directories without counting failures" {
    local dir="${FIXTURE_DIR}/dir-target"
    mkdir -p "${dir}"
    TOTAL_SCRIPTS=1
    FAILED_SCRIPTS=0

    validate_script_accessible "${dir}" "dir-target" "tmp/dir-target" || true

    [ "${TOTAL_SCRIPTS}" -eq 0 ]
    [ "${FAILED_SCRIPTS}" -eq 0 ]
}

@test "validate_function_docs fails on missing and out-of-order sections when enabled" {
    local script="${FIXTURE_DIR}/bad-docs.sh"
    CHECK_FUNCTION_DOCS=true

    cat > "${script}" << 'EOF'
#!/bin/bash
set -euo pipefail

#######################################
# Arguments:
#   None
#
# Globals:
#   None
#
#######################################
function bad_docs {
    echo ok
}
EOF

    run validate_function_docs "${script}"
    [ "$status" -eq 1 ]
    [[ $output == *"Function doc block validation failed"* || $output == *"out of order"* || $output == *"missing"* ]]
}

@test "validate_function_docs passes a well-documented function when enabled" {
    local script="${FIXTURE_DIR}/good-docs.sh"
    CHECK_FUNCTION_DOCS=true

    cat > "${script}" << 'EOF'
#!/bin/bash
set -euo pipefail

#######################################
# good_docs: Example documented function
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Writes ok to stdout
#
# Returns:
#   0
#
#######################################
function good_docs {
    echo ok
}
EOF

    run validate_function_docs "${script}"
    [ "$status" -eq 0 ]
}

@test "validate_function_docs skips when CHECK_FUNCTION_DOCS is false" {
    local script="${FIXTURE_DIR}/undocumented.sh"
    CHECK_FUNCTION_DOCS=false

    cat > "${script}" << 'EOF'
#!/bin/bash
set -euo pipefail
function undocumented {
    echo ok
}
EOF

    run validate_function_docs "${script}"
    [ "$status" -eq 0 ]
}

@test "collect_bats_failures_from_tap records failing tests and summary" {
    local tap_file="${BATS_TEST_TMPDIR}/failures.tap"
    cat > "${tap_file}" << 'TAP'
1..2
not ok 1 broken case
# (in test file scripts/demo.bats, line 10)
ok 2 passes
TAP

    collect_bats_failures_from_tap "${tap_file}"
    [ "${#BATS_FAILED_TESTS[@]}" -eq 1 ]
    [[ ${BATS_FAILED_TESTS[0]} == *"scripts/demo.bats"* ]]
    [[ ${BATS_FAILED_TESTS[0]} == *"broken case"* ]]
    [[ ${BATS_SUMMARY} == *"2 tests, 1 failures"* ]]
}

@test "print_summary_bats_results reports incomplete bats runs" {
    BATS_FAILED_TESTS=()
    BATS_EXIT_CODE=2
    BATS_SUMMARY=""

    run print_summary_bats_results
    [ "$status" -eq 0 ]
    [[ $output == *"did not complete successfully (exit 2)"* ]]
    [[ $output == *"no TAP summary captured"* ]]
}

@test "print_bats_output omits runner section when failing tests are recorded" {
    VERBOSE=false
    local tap_file="${BATS_TEST_TMPDIR}/fail.tap"
    printf '%s\n' '1..1' 'not ok 1 broken case' "# (in test file scripts/demo.bats, line 3)" > "${tap_file}"

    run print_bats_output "${tap_file}" 1
    [ "$status" -eq 0 ]
    [[ $output == *"not ok 1 broken case"* ]]
    [[ $output != *"non-TAP lines"* ]]
}

@test "print_bats_output surfaces runner errors when exit is non-zero without failing tests" {
    VERBOSE=false
    local tap_file="${BATS_TEST_TMPDIR}/runner_error.tap"
    printf '%s\n' '1..2' 'ok 1 a' 'ok 2 b' '[ERRO] wait cmd #1: WaitDelay expired' > "${tap_file}"

    run print_bats_output "${tap_file}" 1
    [ "$status" -eq 0 ]
    [[ $output == *"non-TAP lines"* ]]
    [[ $output == *"WaitDelay expired"* ]]
    [[ $output != *"ok 1 a"* ]]
}

@test "print_summary_overall_result reports mixed script and bats failures" {
    FAILED_SCRIPTS=1
    BATS_FAILED_TESTS=("scripts/demo.bats: broken")
    BATS_EXIT_CODE=1
    WARNINGS_COUNT=0
    WARNING_SCRIPTS_LIST=()

    run print_summary_overall_result
    [ "$status" -eq 0 ]
    [[ $output == *"Validation failed: 1 script(s) and 1 bats test(s)"* ]]
}

@test "print_summary_overall_result reports incomplete bats when no failures recorded" {
    FAILED_SCRIPTS=0
    BATS_FAILED_TESTS=()
    BATS_EXIT_CODE=3
    WARNINGS_COUNT=0
    WARNING_SCRIPTS_LIST=()

    run print_summary_overall_result
    [ "$status" -eq 0 ]
    [[ $output == *"incomplete bats run (exit 3)"* ]]
}

@test "analyze_functions succeeds in verbose mode for loop-detect _init.sh" {
    VERBOSE=true
    local script
    script="$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [[ -f ${script} ]]

    run analyze_functions "${script}"
    [ "$status" -eq 0 ]
    [[ $output == *"No functions found in: _init.sh"* ]]
}

@test "check_complexity succeeds in verbose mode for loop-detect _init.sh" {
    VERBOSE=true
    local script
    script="$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [[ -f ${script} ]]

    run check_complexity "${script}"
    [ "$status" -eq 0 ]
    [[ $output == *"Functions: 0"* ]]
}

@test "run_script_validation_steps succeeds in verbose mode for loop-detect _init.sh" {
    VERBOSE=true
    CHECK_FUNCTION_DOCS=false
    local script validation_passed=true shellcheck_passed=true
    script="$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [[ -f ${script} ]]

    run_script_validation_steps "${script}" validation_passed shellcheck_passed
    [ "${validation_passed}" = "true" ]
    [ "${shellcheck_passed}" = "true" ]
}

@test "find_bats_tests returns all tests when unscoped and no --tests paths" {
    IS_SCOPED=false
    TEST_PATHS=()

    run find_bats_tests
    [ "$status" -eq 0 ]
    local count
    count=$(printf '%s
' "$output" | sed '/^$/d' | wc -l)
    [ "$count" -gt 80 ]
}

@test "find_bats_tests returns all tests when script scope is limited and --tests omitted" {
    IS_SCOPED=true
    TEST_PATHS=()

    run find_bats_tests
    [ "$status" -eq 0 ]
    local count
    count=$(printf '%s
' "$output" | sed '/^$/d' | wc -l)
    [ "$count" -gt 80 ]
}

@test "find_bats_tests limits to --tests directory" {
    TEST_PATHS=("test/bats/scripts/lib")

    run find_bats_tests
    [ "$status" -eq 0 ]
    [[ $output == *"test/bats/scripts/lib/common.bats"* ]]
    [[ $output != *"test/bats/scripts/shell-script/validate.bats"* ]]
}

@test "find_bats_tests accepts a single --tests file" {
    TEST_PATHS=("test/bats/scripts/shell-script/validate.bats")

    run find_bats_tests
    [ "$status" -eq 0 ]
    [[ $output == *"test/bats/scripts/shell-script/validate.bats"* ]]
    [[ $(printf '%s
' "$output" | sed '/^$/d' | wc -l) -eq 1 ]]
}

@test "find_bats_tests honors --skip-tests" {
    SKIP_TESTS=true

    run find_bats_tests
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

_mock_bats_env() {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    printf '#!/bin/bash\necho "$*" > "%s/bats_args"\necho "1..1"\necho "ok 1 mock"\n' "${BATS_TEST_TMPDIR}" > "${BATS_TEST_TMPDIR}/bin/bats"
    printf '#!/bin/bash\nexit 0\n' > "${BATS_TEST_TMPDIR}/bin/rush"
    chmod +x "${BATS_TEST_TMPDIR}/bin/bats" "${BATS_TEST_TMPDIR}/bin/rush"
    touch "${BATS_TEST_TMPDIR}/a.bats"
}

@test "run_bats_tests passes --jobs and a parallel runner when one is installed" {
    _mock_bats_env
    run bash -c "PATH='${BATS_TEST_TMPDIR}/bin':/usr/bin:/bin; BATS_JOBS=4; export BATS_JOBS; source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && TEST_PATHS=(x) && run_bats_tests '${BATS_TEST_TMPDIR}/a.bats'"
    [ "$status" -eq 0 ]
    [[ $(cat "${BATS_TEST_TMPDIR}/bats_args") == *"--jobs 4 --parallel-binary-name "*" --no-parallelize-within-files"* ]]
}

@test "run_bats_tests stays serial when BATS_JOBS=1" {
    _mock_bats_env
    run bash -c "PATH='${BATS_TEST_TMPDIR}/bin':/usr/bin:/bin; BATS_JOBS=1; export BATS_JOBS; source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && TEST_PATHS=(x) && run_bats_tests '${BATS_TEST_TMPDIR}/a.bats'"
    [ "$status" -eq 0 ]
    [[ $(cat "${BATS_TEST_TMPDIR}/bats_args") != *"--jobs"* ]]
}

@test "parse_arguments --changed-only limits scripts and bats suites to uncommitted git changes" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/a" "${repo}/b"
    echo 'x' > "${repo}/a/old.sh"
    bats_git_commit "${repo}" init
    echo 'x' > "${repo}/a/new.sh"
    echo 'x' > "${repo}/b/other.sh"
    echo 'x' > "${repo}/a/t.bats"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${repo}' && parse_arguments --changed-only a && echo \"S=\${SEARCH_PATHS[*]} T=\${TEST_PATHS[*]} SS=\$SKIP_SCRIPTS ST=\$SKIP_TESTS\""
    [ "$status" -eq 0 ]
    [[ $output == *"S=a/new.sh T=a/t.bats SS=false ST=false"* ]]
}

@test "parse_arguments --changed-only skips scripts and tests when nothing changed" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    echo 'x' > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${repo}' && parse_arguments --changed-only && echo \"S=\${#SEARCH_PATHS[@]} SS=\$SKIP_SCRIPTS ST=\$SKIP_TESTS\""
    [ "$status" -eq 0 ]
    [[ $output == *"S=0 SS=true ST=true"* ]]
}

@test "find_paired_bats_tests emits only existing suites that mirror the given sh paths" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && find_paired_bats_tests scripts/lib/common.sh scripts/lib/no_such_script.sh README.md"
    [ "$status" -eq 0 ]
    [ "$output" = "test/bats/scripts/lib/common.bats" ]
}

@test "parse_arguments --changed-only resolves changes from the workspace root when run from a subdirectory" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/sub/deep"
    echo 'x' > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    echo 'x' > "${repo}/top.sh"
    run bash -c "cd '${repo}/sub/deep' && source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && parse_arguments --changed-only && echo \"PWD=\$PWD\" && echo \"S=\${SEARCH_PATHS[*]}\" && echo \"WR=\$WORKSPACE_ROOT\""
    [ "$status" -eq 0 ]
    [[ $output == *"PWD=${repo}/sub/deep"* ]]
    [[ $output == *"S=top.sh"* ]]
    [[ $output == *"WR=${repo}"* ]]
}

@test "find_changed_shell_scripts lists sh files and executable shell-shebang files only" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/tools" "${repo}/bin"
    echo 'x' > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    printf '#!/bin/bash\n' > "${repo}/tools/deploy"
    chmod +x "${repo}/tools/deploy"
    printf '#!/bin/bash\n' > "${repo}/tools/not_exec"
    printf '#!/usr/bin/env python3\n' > "${repo}/tools/tool"
    chmod +x "${repo}/tools/tool"
    printf 'echo hi\n' > "${repo}/lib.sh"
    printf '#!/bin/sh\n' > "${repo}/bin/run"
    chmod +x "${repo}/bin/run"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && find_changed_shell_scripts"
    [ "$status" -eq 0 ]
    [ "$output" = $'bin/run\nlib.sh\ntools/deploy' ]
}

@test "parse_arguments --changed-only fails for a scope path that does not exist" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    echo x > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${repo}' && parse_arguments --changed-only no/such/path"
    [ "$status" -ne 0 ]
    [[ $output == *"Path does not exist"* ]]
}

@test "find_paired_bats_tests honors the BATS_MIRROR_ROOT override" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${repo}/scripts" "${repo}/spec/scripts"
    echo x > "${repo}/scripts/a.sh"
    echo x > "${repo}/spec/scripts/a.bats"
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${repo}' BATS_MIRROR_ROOT=spec find_paired_bats_tests scripts/a.sh"
    [ "$status" -eq 0 ]
    [ "$output" = "spec/scripts/a.bats" ]
}

@test "find_changed_shell_scripts includes agent directories like a full run" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/.claude/skills/x"
    echo x > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    echo 'echo hi' > "${repo}/.claude/skills/x/run.sh"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && find_changed_shell_scripts"
    [ "$status" -eq 0 ]
    [ "$output" = ".claude/skills/x/run.sh" ]
}

@test "parse_arguments accepts script and tests paths that exist" {
    mkdir -p "${FIXTURE_DIR}/t"
    echo 'echo hi' > "${FIXTURE_DIR}/a.sh"
    WORKSPACE_ROOT="${FIXTURE_DIR}"
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${FIXTURE_DIR}' && parse_arguments a.sh --tests t"
    [ "$status" -eq 0 ]
}

@test "parse_arguments fails for a script path that does not exist" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${FIXTURE_DIR}' && parse_arguments scripts/typo.sh"
    [ "$status" -ne 0 ]
    [[ $output == *"Path does not exist: scripts/typo.sh"* ]]
}

@test "parse_arguments rejects an unknown option" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && parse_arguments --no-such-option"
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option"* ]]
}

@test "parse_arguments sets the shared flags and collects several paths" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='$(bats_workspace_root)' && parse_arguments -q --skip-tests scripts/lib/common.sh scripts/lib/all.sh && echo \"q=\${QUIET} v=\${VERBOSE} skip=\${SKIP_TESTS} n=\${#SEARCH_PATHS[@]}\""
    [ "$status" -eq 0 ]
    [[ $output == *"q=true v=false skip=true n=2"* ]]
}

@test "parse_arguments ignores a missing tests path when tests are skipped" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${FIXTURE_DIR}' && parse_arguments --skip-tests --tests no/such.bats"
    [ "$status" -eq 0 ]
}

@test "parse_arguments selects the repository root when a path exists only relative to it" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${FIXTURE_DIR}' && parse_arguments scripts/lib/common.sh && echo root=\${WORKSPACE_ROOT}"
    [ "$status" -eq 0 ]
    [[ $output == *"root=$(bats_workspace_root)"* ]]
}

@test "parse_arguments fails for a tests path that does not exist" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && WORKSPACE_ROOT='${FIXTURE_DIR}' && parse_arguments --tests no/such.bats"
    [ "$status" -ne 0 ]
    [[ $output == *"Path does not exist: no/such.bats"* ]]
}

@test "validate_shebang --fix preserves the executable mode of the script" {
    printf 'echo hi\n' > "${FIXTURE_DIR}/noshebang.sh"
    chmod 755 "${FIXTURE_DIR}/noshebang.sh"
    AUTO_FIX=true
    run bash -c "umask 027; source '$(bats_workspace_root)/scripts/shell-script/validate.sh'; AUTO_FIX=true; validate_shebang '${FIXTURE_DIR}/noshebang.sh'"
    [ "$status" -eq 0 ]
    [ "$(head -1 "${FIXTURE_DIR}/noshebang.sh")" = "#!/bin/bash" ]
    [ -x "${FIXTURE_DIR}/noshebang.sh" ]
    [ "$(stat -c '%a' "${FIXTURE_DIR}/noshebang.sh")" = "755" ]
}

@test "parse_arguments rejects -q combined with -v" {
    run bash -c "source '$(bats_workspace_root)/scripts/shell-script/validate.sh' && parse_arguments -q -v"
    [ "$status" -ne 0 ]
    [[ $output == *"--quiet and --verbose cannot be combined"* ]]
}
