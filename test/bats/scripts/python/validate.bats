#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/python/validate.sh
#
# Use cases:
# - the default run executes ruff check, ruff format --check, and pytest in that order and passes
# - a failing step fails the run without stopping the later steps (no fail-fast)
# - --fix runs ruff check --fix and ruff format without --check
# - --skip-tests skips pytest and does not require it
# - pytest exit code 5 (no tests collected) is reported as SKIP, not FAIL; any other non-zero code is FAIL|exit N
# - a ruff format --check failure is reported as FAIL and fails the run
# - path arguments scope ruff; pytest gets only directories and test files, and is skipped when none remain
# - --changed-only checks only changed Python files (narrowed by path arguments) and exits 0 without running tools when none changed
# - a missing ruff stops the run before any check
# - a missing path, a non-Python file, an unknown option, and -q with -v are rejected
# - --quiet drops section banners and keeps the final result
# - --help documents the shared validator flags

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

# shellcheck disable=SC1091
source "$(bats_support_dir)/shell_tool_mock.bash"

# run ! (expected non-zero status) needs Bats 1.5.0
bats_require_minimum_version 1.5.0

VALIDATE_SCRIPT="$(bats_workspace_root)/scripts/python/validate.sh"

setup() {
    WORK_DIR="${BATS_TEST_TMPDIR}/work"
    mkdir -p "${WORK_DIR}/src" "${WORK_DIR}/tests"
    echo 'x = 1' > "${WORK_DIR}/src/app.py"
    echo 'def test_x(): pass' > "${WORK_DIR}/tests/test_app.py"
    export CALLS_FILE="${BATS_TEST_TMPDIR}/calls"
    : > "${CALLS_FILE}"
    # Mocks record "<tool> <args>" and exit with the code the test sets
    mock_shell_tool_setup
    mock_tool_write ruff << 'EOF'
#!/usr/bin/env bash
echo "ruff $*" >> "${CALLS_FILE}"
if [[ $1 == "check" ]]; then exit "${RUFF_CHECK_EXIT:-0}"; fi
exit "${RUFF_FORMAT_EXIT:-0}"
EOF
    mock_tool_write pytest << 'EOF'
#!/usr/bin/env bash
echo "pytest${*:+ $*}" >> "${CALLS_FILE}"
exit "${PYTEST_EXIT:-0}"
EOF
}

teardown() {
    mock_shell_tool_teardown
}

@test "--changed-only checks only changed python files" {
    bats_git_fresh_repo "${WORK_DIR}/repo"
    echo 'a = 1' > "${WORK_DIR}/repo/a.py"
    echo 'b = 1' > "${WORK_DIR}/repo/b.py"
    bats_git_commit "${WORK_DIR}/repo" init
    echo 'a = 2' > "${WORK_DIR}/repo/a.py"
    echo 'x' > "${WORK_DIR}/repo/notes.md"
    run bash -c "cd '${WORK_DIR}/repo' && '${VALIDATE_SCRIPT}' --changed-only"
    [ "$status" -eq 0 ]
    grep -qx 'ruff check --force-exclude a.py' "${CALLS_FILE}"
    grep -qx 'ruff format --check --force-exclude a.py' "${CALLS_FILE}"
    run ! grep -q 'b.py' "${CALLS_FILE}"
}

@test "--changed-only exits 0 without running tools when no python file changed" {
    bats_git_fresh_repo "${WORK_DIR}/repo"
    echo 'x' > "${WORK_DIR}/repo/readme.md"
    bats_git_commit "${WORK_DIR}/repo" init
    echo 'y' > "${WORK_DIR}/repo/readme.md"
    run bash -c "cd '${WORK_DIR}/repo' && '${VALIDATE_SCRIPT}' --changed-only"
    [ "$status" -eq 0 ]
    [[ $output == *"VALIDATION_RESULT tool=python status=PASS"* ]]
    [[ $output == *"changed_only"*"SKIP"* ]]
    [ ! -s "${CALLS_FILE}" ]
}

@test "--changed-only with a path argument checks only changed files under that path" {
    bats_git_fresh_repo "${WORK_DIR}/repo"
    mkdir -p "${WORK_DIR}/repo/pkg" "${WORK_DIR}/repo/other"
    echo 'a = 1' > "${WORK_DIR}/repo/pkg/a.py"
    echo 'b = 1' > "${WORK_DIR}/repo/other/b.py"
    bats_git_commit "${WORK_DIR}/repo" init
    echo 'a = 2' > "${WORK_DIR}/repo/pkg/a.py"
    echo 'b = 2' > "${WORK_DIR}/repo/other/b.py"
    run bash -c "cd '${WORK_DIR}/repo' && '${VALIDATE_SCRIPT}' --changed-only pkg"
    [ "$status" -eq 0 ]
    grep -qx 'ruff check --force-exclude pkg/a.py' "${CALLS_FILE}"
    grep -qx 'ruff format --check --force-exclude pkg/a.py' "${CALLS_FILE}"
    run ! grep -q 'other/b.py' "${CALLS_FILE}"
}

@test "--fix runs ruff check --fix and ruff format without --check" {
    run bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}' --fix --skip-tests"
    [ "$status" -eq 0 ]
    grep -qx 'ruff check --fix --force-exclude .' "${CALLS_FILE}"
    grep -qx 'ruff format --force-exclude .' "${CALLS_FILE}"
}

@test "--help documents the shared validator flags" {
    run bash "${VALIDATE_SCRIPT}" --help
    [ "$status" -eq 0 ]
    local flag
    for flag in --help --verbose --quiet --fix --changed-only --skip-tests; do
        [[ $output == *"${flag}"* ]]
    done
}

@test "--quiet drops section banners and keeps the final result" {
    run bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}' --quiet"
    [ "$status" -eq 0 ]
    [[ $output != *"#----"* ]]
    [[ $output == *"VALIDATION_RESULT tool=python status=PASS"* ]]
}

@test "--skip-tests skips pytest and does not require it" {
    rm "${SHELL_TOOL_MOCK_DIR}/pytest"
    run env PATH="${SHELL_TOOL_MOCK_DIR}:/usr/bin:/bin" bash -c "command -v pytest"
    if [[ $status -eq 0 ]]; then
        skip "pytest is installed in a system directory"
    fi
    run env PATH="${SHELL_TOOL_MOCK_DIR}:/usr/bin:/bin" bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}' --skip-tests"
    [ "$status" -eq 0 ]
    [[ $output == *"CHECK name=pytest status=SKIP"* ]]
    run ! grep -q '^pytest' "${CALLS_FILE}"
}

@test "a failing step fails the run without stopping the later steps" {
    run env RUFF_CHECK_EXIT=1 bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}'"
    [ "$status" -ne 0 ]
    [[ $output == *"VALIDATION_RESULT tool=python status=FAIL"* ]]
    [[ $output == *"CHECK name=ruff_check status=FAIL"* ]]
    [[ $output == *"CHECK name=ruff_format status=PASS"* ]]
    grep -q '^pytest' "${CALLS_FILE}"
}

@test "a missing path, a non-Python file, an unknown option, and -q with -v are rejected" {
    run bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}' no-such-dir"
    [ "$status" -ne 0 ]
    [[ $output == *"does not exist"* ]]
    echo 'x' > "${WORK_DIR}/notes.txt"
    run bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}' notes.txt"
    [ "$status" -ne 0 ]
    [[ $output == *"not a directory or Python file"* ]]
    run bash "${VALIDATE_SCRIPT}" --bogus
    [ "$status" -ne 0 ]
    [[ $output == *"Unknown option"* ]]
    run bash "${VALIDATE_SCRIPT}" -q -v
    [ "$status" -ne 0 ]
    [[ $output == *"cannot be combined"* ]]
}

@test "a missing ruff stops the run before any check" {
    rm "${SHELL_TOOL_MOCK_DIR}/ruff"
    run env PATH="${SHELL_TOOL_MOCK_DIR}:/usr/bin:/bin" bash -c "command -v ruff"
    if [[ $status -eq 0 ]]; then
        skip "ruff is installed in a system directory"
    fi
    run env PATH="${SHELL_TOOL_MOCK_DIR}:/usr/bin:/bin" bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}'"
    [ "$status" -ne 0 ]
    [[ $output == *"Missing required tools"*"ruff"* ]]
    [ ! -s "${CALLS_FILE}" ]
}

@test "path arguments scope ruff and pass only directories and test files to pytest" {
    run bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}' src/app.py tests tests/test_app.py"
    [ "$status" -eq 0 ]
    grep -qx 'ruff check --force-exclude src/app.py tests tests/test_app.py' "${CALLS_FILE}"
    grep -qx 'pytest tests tests/test_app.py' "${CALLS_FILE}"
}

@test "pytest exit code 2 is reported as FAIL and fails the run" {
    run env PYTEST_EXIT=2 bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}'"
    [ "$status" -ne 0 ]
    [[ $output == *"VALIDATION_RESULT tool=python status=FAIL"* ]]
    [[ $output == *'CHECK name=pytest status=FAIL detail="exit 2"'* ]]
}

@test "pytest exit code 5 is reported as SKIP" {
    run env PYTEST_EXIT=5 bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *"CHECK name=pytest status=SKIP"*"no tests collected"* ]]
}

@test "pytest is skipped when the paths hold no directory or test file" {
    run bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}' src/app.py"
    [ "$status" -eq 0 ]
    [[ $output == *"CHECK name=pytest status=SKIP"* ]]
    run ! grep -q '^pytest' "${CALLS_FILE}"
}

@test "ruff format --check failure fails the run" {
    run env RUFF_FORMAT_EXIT=1 bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}'"
    [ "$status" -ne 0 ]
    [[ $output == *"VALIDATION_RESULT tool=python status=FAIL"* ]]
    [[ $output == *"CHECK name=ruff_check status=PASS"* ]]
    [[ $output == *"CHECK name=ruff_format status=FAIL"* ]]
    [[ $output == *"ruff format found unformatted files"* ]]
}

@test "the default run executes ruff check, ruff format --check, and pytest in order" {
    run bash -c "cd '${WORK_DIR}' && '${VALIDATE_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *"VALIDATION_RESULT tool=python status=PASS"* ]]
    run cat "${CALLS_FILE}"
    [ "${lines[0]}" = "ruff check --force-exclude ." ]
    [ "${lines[1]}" = "ruff format --check --force-exclude ." ]
    [ "${lines[2]}" = "pytest" ]
}
