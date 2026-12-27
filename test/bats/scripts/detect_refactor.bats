#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/repo-maintenance/.apm/skills/refactor/scripts/detect_refactor.sh
#
# Use cases:
# - detect_refactor.sh emits error JSON when jq is missing
# - detect_refactor.sh emits valid ok JSON with skip when no scan targets match
# - detect_refactor.sh ignores comment-only duplicate blocks (function doc templates)
# - detect_refactor.sh scans files matched by a single-star REFACTOR_SCAN_GLOBS glob
# - detect_refactor.sh reports duplication_block for repeated line blocks in one file
# - detect_refactor.sh reports duplication_block across files in the scan set
# - detect_refactor.sh reports physical line ranges when blank lines separate blocks
# - detect_refactor.sh caps hints per kind so duplication_block never crowds out oversized_unit
# - detect_refactor.sh emits one duplication_block hint per file pair, widening overlapping windows and counting separate regions
# - detect_refactor.sh keeps legacy-encoded text files (invalid UTF-8) in the scan
# - detect_refactor.sh skips binary files
# - detect_refactor.sh reports oversized_unit when file exceeds line threshold
# - detect_refactor.sh scans all tracked files when REFACTOR_SCAN_GLOBS is blank or unset
# - detect_refactor.sh skips lockfiles when scanning all tracked files
# - detect_refactor.sh scans the whole repository when run from a subdirectory
# - detect_refactor.sh scans changed files for range scope with --since
# - detect_refactor.sh scans staged files only for staged scope
# - detect_refactor.sh reports oversized_unit for staged file in staged scope
# - detect_refactor.sh reports per-file line numbers for cross-file duplication
# - detect_refactor.sh returns error JSON for invalid range scope
# - detect_refactor.sh returns error JSON when --since is not a commit
# - detect_refactor.sh scans a file with a non-ASCII path in all, range and staged scope
# - detect_refactor.sh keeps only scan files inside --paths paths and globs
# - detect_refactor.sh returns error JSON when --paths has no value
# - detect_refactor.sh skips secret and private key files, including root-level ones

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    TARGET_SCRIPT="$(apm_skill_script_path refactor detect_refactor.sh)"
    git_test_repo_setup
}

@test "detect_refactor.sh emits error JSON when jq is missing" {
    local fakebin exe base dir

    fakebin="${BATS_TEST_TMPDIR}/fakebin"
    mkdir -p "${fakebin}"
    for dir in /usr/bin /bin; do
        for exe in "${dir}"/*; do
            base="$(basename "${exe}")"
            [[ ${base} == "jq" ]] && continue
            [[ -e "${fakebin}/${base}" ]] && continue
            ln -sf "${exe}" "${fakebin}/${base}"
        done
    done

    git_test_repo_commit "init"
    run env PATH="${fakebin}" bash "${TARGET_SCRIPT}" --scope all
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and (.message | contains("Missing required tools"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh emits valid ok JSON with skip when no scan targets match" {
    git_test_repo_commit "init"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='docs/**' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '.skip == true and (.hints | length) == 0' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh ignores comment-only duplicate blocks" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    cat > "${GIT_TEST_REPO}/scripts/a.sh" << 'EOF'
#!/bin/bash
#######################################
# show_usage: Display script usage information
#
# Arguments:
#   None
#
# Global Variables:
#   None
#
# Returns:
#   Exits with code 0
#
# Usage:
#   show_usage
#
#######################################
function show_usage {
    echo usage_a
}

#######################################
# output_json: Print structured JSON result
#
# Arguments:
#   None
#
# Global Variables:
#   None
#
# Returns:
#   None
#
# Usage:
#   output_json
#
#######################################
function output_json {
    echo json_a
}
EOF
    cat > "${GIT_TEST_REPO}/scripts/b.sh" << 'EOF'
#!/bin/bash
#######################################
# show_usage: Display script usage information
#
# Arguments:
#   None
#
# Global Variables:
#   None
#
# Returns:
#   Exits with code 0
#
# Usage:
#   show_usage
#
#######################################
function show_usage {
    echo usage_b
}

#######################################
# output_json: Print structured JSON result
#
# Arguments:
#   None
#
# Global Variables:
#   None
#
# Returns:
#   None
#
# Usage:
#   output_json
#
#######################################
function output_json {
    echo json_b
}
EOF
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add scripts with identical function doc templates"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='4' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '.skip == true or ([.hints[] | select(.kind == "duplication_block")] | length) == 0' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh reports duplication_block for repeated line blocks in one file" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    cat > "${GIT_TEST_REPO}/scripts/a.sh" << 'EOF'
#!/bin/bash
run_block() {
    echo one
    echo two
    echo three
    echo four
    echo one
    echo two
    echo three
    echo four
}
EOF
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add duplicate block script"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='4' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '.skip == false and ([.hints[] | select(.kind == "duplication_block")] | length) >= 1' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh reports duplication_block across files in the scan set" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    cat > "${GIT_TEST_REPO}/scripts/a.sh" << 'EOF'
#!/bin/bash
echo block_line_1
echo block_line_2
echo block_line_3
echo block_line_4
EOF
    cat > "${GIT_TEST_REPO}/scripts/b.sh" << 'EOF'
#!/bin/bash
echo other
echo block_line_1
echo block_line_2
echo block_line_3
echo block_line_4
EOF
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add cross-file duplicate scripts"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='4' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '
        .skip == false
        and ([.hints[] | select(.kind == "duplication_block")] | length) >= 1
        and ([.hints[] | select(.detail | contains("scripts/b.sh"))] | length) >= 1
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh reports physical line ranges when blank lines separate blocks" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    cat > "${GIT_TEST_REPO}/scripts/a.sh" << 'EOF'
#!/bin/bash
echo one
echo two

echo three
echo four
echo five
echo six
echo seven
echo eight
echo one
echo two

echo three
echo four
echo five
echo six
echo seven
echo eight
EOF
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add duplicate block with blank lines"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='8' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '
        .skip == false
        and ([.hints[] | select(.kind == "duplication_block")] | length) >= 1
        and ([.hints[] | select(.detail | test("lines 2-10 duplicate scripts/a.sh:11-19"))] | length) >= 1
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh caps hints per kind so duplication_block never crowds out oversized_unit" {
    local i
    mkdir -p "${GIT_TEST_REPO}/scripts"
    for i in $(seq 1 25); do
        {
            echo '#!/bin/bash'
            seq 1 15 | sed 's/^/echo line_/'
        } > "${GIT_TEST_REPO}/scripts/big_${i}.sh"
    done
    cat > "${GIT_TEST_REPO}/scripts/dup_a.sh" << 'EOF'
#!/bin/bash
echo shared_1
echo shared_2
echo shared_3
echo shared_4
EOF
    cat > "${GIT_TEST_REPO}/scripts/dup_b.sh" << 'EOF'
#!/bin/bash
echo shared_1
echo shared_2
echo shared_3
echo shared_4
EOF
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add oversized files and cross-file duplication"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='4' REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_MAX_HINTS='5' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '
        .skip == false
        and ([.hints[] | select(.kind == "duplication_block")] | length) == 5
        and ([.hints[] | select(.kind == "oversized_unit")] | length) == 5
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh emits one duplication_block hint per file pair, widening overlapping windows and counting separate regions" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    {
        seq 1 6 | sed 's/^/echo first_/'
        echo 'echo only_a'
        seq 1 6 | sed 's/^/echo second_/'
    } > "${GIT_TEST_REPO}/scripts/pair_a.sh"
    {
        seq 1 6 | sed 's/^/echo first_/'
        echo 'echo only_b'
        seq 1 6 | sed 's/^/echo second_/'
    } > "${GIT_TEST_REPO}/scripts/pair_b.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add a file pair with two shared blocks"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='4' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '
        ([.hints[] | select(.kind == "duplication_block")] | length) == 1
        and (.hints[0].detail | startswith("lines 1-6 duplicate scripts/pair_b.sh:1-6"))
        and (.hints[0].detail | contains("other places"))
        and .hints[0].lines == 6
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh skips binary files" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    local i
    for i in a b; do
        seq 1 12 | sed 's/^/echo bin_/; s/$/\x00/' > "${GIT_TEST_REPO}/scripts/blob_${i}.bin"
    done
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add identical binary files"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='4' REFACTOR_OVERSIZED_FILE_LINES='2' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '.skip == true and (.hints | length) == 0' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh scans files matched by a single-star REFACTOR_SCAN_GLOBS glob" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    {
        echo '#!/bin/bash'
        for i in $(seq 1 20); do
            echo "echo unique_line_${i}"
        done
    } > "${GIT_TEST_REPO}/scripts/big.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add big script"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/*.sh' REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and ([.hints[] | select(.kind == "oversized_unit")] | length) >= 1' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh reports oversized_unit when file exceeds line threshold" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    {
        echo '#!/bin/bash'
        for i in $(seq 1 20); do
            echo "echo unique_line_${i}"
        done
    } > "${GIT_TEST_REPO}/scripts/big.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add big script"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '.skip == false and ([.hints[] | select(.kind == "oversized_unit")] | length) >= 1' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh scans all tracked files when REFACTOR_SCAN_GLOBS is blank" {
    mkdir -p "${GIT_TEST_REPO}/other"
    {
        echo '#!/bin/bash'
        for i in $(seq 1 20); do
            echo "echo unique_line_${i}"
        done
    } > "${GIT_TEST_REPO}/other/big.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add big script"

    git_test_repo_run "REFACTOR_SCAN_GLOBS=' , ' REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '[.hints[] | select(.path == "other/big.sh")] | length >= 1' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh scans all tracked files when REFACTOR_SCAN_GLOBS is unset" {
    mkdir -p "${GIT_TEST_REPO}/other"
    {
        echo '#!/bin/bash'
        for i in $(seq 1 20); do
            echo "echo unique_line_${i}"
        done
    } > "${GIT_TEST_REPO}/other/big.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add big script"

    git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '[.hints[] | select(.path == "other/big.sh")] | length >= 1' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh skips lockfiles when scanning all tracked files" {
    {
        for i in $(seq 1 20); do
            echo "locked_line_${i}: value"
        done
    } > "${GIT_TEST_REPO}/tool.lock.yaml"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add lockfile"

    git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '[.hints[] | select(.path == "tool.lock.yaml")] | length == 0' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh scans the whole repository when run from a subdirectory" {
    mkdir -p "${GIT_TEST_REPO}/other" "${GIT_TEST_REPO}/sub"
    {
        echo '#!/bin/bash'
        for i in $(seq 1 20); do
            echo "echo unique_line_${i}"
        done
    } > "${GIT_TEST_REPO}/other/big.sh"
    echo "x" > "${GIT_TEST_REPO}/sub/small.txt"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add files"

    git_test_repo_run "cd sub && REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '[.hints[] | select(.path == "other/big.sh")] | length >= 1' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh scans changed files for range scope with --since" {
    git_test_repo_commit "init"
    local since_sha
    since_sha="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"

    mkdir -p "${GIT_TEST_REPO}/scripts"
    cat > "${GIT_TEST_REPO}/scripts/range.sh" << 'EOF'
#!/bin/bash
echo range_1
echo range_2
echo range_3
echo range_4
EOF
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add range script"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='50' REFACTOR_OVERSIZED_FILE_LINES='2' bash '${TARGET_SCRIPT}' --scope range --since '${since_sha}'"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "range" "${since_sha}"
    run jq -e '
        .skip == false
        and (.commit_range | startswith("'"${since_sha}"'"))
        and ([.hints[] | select(.path == "scripts/range.sh" and .kind == "oversized_unit")] | length) == 1
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

# - detect_refactor.sh reports per-file line numbers for cross-file duplication
@test "detect_refactor.sh scans a non-ASCII path in every scope" {
    git_test_repo_commit "init"
    local since_sha scope
    since_sha="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" config core.quotePath true
    printf 'echo 1\necho 2\necho 3\necho 4\n' > "${GIT_TEST_REPO}/日本.sh"
    git -C "${GIT_TEST_REPO}" add -A
    for scope in "staged" "all" "range --since ${since_sha}"; do
        git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='2' bash '${TARGET_SCRIPT}' --scope ${scope}"
        [ "$status" -eq 0 ]
        jq -e '[.hints[] | select(.path == "日本.sh")] | length > 0' <<< "${output}"
        # range reads commits, so commit before it
        git -C "${GIT_TEST_REPO}" diff --cached --quiet || git -C "${GIT_TEST_REPO}" commit -q -m "add"
    done
}

@test "detect_refactor.sh returns error JSON when --since is not a commit" {
    git_test_repo_commit "init"
    git_test_repo_run "bash '${TARGET_SCRIPT}' --scope range --since 1111111111111111111111111111111111111111"
    [ "$status" -eq 1 ]
    assert_detect_refactor_error_json "${output}" "--since is not a commit"
}

@test "detect_refactor.sh returns error JSON for invalid range scope" {
    git_test_repo_commit "init"

    git_test_repo_run "bash '${TARGET_SCRIPT}' --scope range"
    [ "$status" -eq 1 ]
    assert_detect_refactor_error_json "${output}" "range scope requires --since"
}

@test "detect_refactor.sh scans staged files only for staged scope" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    {
        echo '#!/bin/bash'
        for i in $(seq 1 20); do
            echo "echo committed_${i}"
        done
    } > "${GIT_TEST_REPO}/scripts/committed_big.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add committed big script"

    cat > "${GIT_TEST_REPO}/scripts/staged_only.sh" << 'EOF'
#!/bin/bash
echo staged_only_line
EOF
    git -C "${GIT_TEST_REPO}" add scripts/staged_only.sh

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope staged"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "staged"
    run jq -e '
        .commit_range == "staged"
        and .skip == true
        and ([.hints[] | select(.path == "scripts/committed_big.sh")] | length) == 0
    ' <<< "${output}"
    [ "$status" -eq 0 ]

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and ([.hints[] | select(.path == "scripts/committed_big.sh" and .kind == "oversized_unit")] | length) >= 1
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh reports oversized_unit for staged file in staged scope" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    touch "${GIT_TEST_REPO}/README"
    git -C "${GIT_TEST_REPO}" add README
    git -C "${GIT_TEST_REPO}" commit -q -m "init"

    {
        echo '#!/bin/bash'
        for i in $(seq 1 20); do
            echo "echo staged_big_${i}"
        done
    } > "${GIT_TEST_REPO}/scripts/staged_big.sh"
    git -C "${GIT_TEST_REPO}" add scripts/staged_big.sh

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope staged"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "staged"
    run jq -e '
        .commit_range == "staged"
        and .skip == false
        and ([.hints[] | select(.path == "scripts/staged_big.sh" and .kind == "oversized_unit")] | length) == 1
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh reports per-file line numbers for cross-file duplication" {
    local i
    mkdir -p "${GIT_TEST_REPO}/scripts"
    {
        echo '#!/bin/bash'
        for i in $(seq 1 40); do
            printf 'echo filler_%02d\n' "${i}"
        done
        cat << 'INNER'
echo dup_a
echo dup_b
echo dup_c
echo dup_d
INNER
    } > "${GIT_TEST_REPO}/scripts/a.sh"
    cat > "${GIT_TEST_REPO}/scripts/b.sh" << 'EOF'
#!/bin/bash
echo dup_a
echo dup_b
echo dup_c
echo dup_d
EOF
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add cross-file duplicate with line offset"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_DUP_MIN_LINES='4' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_refactor_ok_json "${output}" "all"
    run jq -e '
        .skip == false
        and ([.hints[] | select(.kind == "duplication_block" and (.detail | contains("scripts/b.sh")))] | length) >= 1
        and ([.hints[] | select(.detail | test("scripts/b.sh:[0-9]+-[0-9]+")) | .detail]
             | all(test("scripts/b.sh:([1-9]|1[0-9]|2[0-9]|3[0-9]|4[0-9]|50)-")))
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh keeps only scan files inside --paths paths and globs" {
    local d
    for d in scripts other; do
        mkdir -p "${GIT_TEST_REPO}/${d}"
        {
            echo '#!/bin/bash'
            for i in $(seq 1 20); do
                echo "echo unique_line_${i}"
            done
        } > "${GIT_TEST_REPO}/${d}/big.sh"
    done
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add big scripts"

    git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all --paths scripts"
    [ "$status" -eq 0 ]
    run jq -e '[.hints[].path] | unique == ["scripts/big.sh"]' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all --paths 'other/*.sh'"
    run jq -e '[.hints[].path] | unique == ["other/big.sh"]' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all --paths nope"
    run jq -e '.skip == true and (.hints | length) == 0' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all --paths ''"
    run jq -e '([.hints[].path] | unique | length) == 2' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh returns error JSON when --paths has no value" {
    git_test_repo_run "bash '${TARGET_SCRIPT}' --paths"
    [ "$status" -eq 1 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh skips secret and private key files, including root-level ones" {
    local f i
    mkdir -p "${GIT_TEST_REPO}/config"
    for f in .env.local id_rsa server.pem config/credentials.json normal.sh; do
        {
            echo '#!/bin/bash'
            for i in $(seq 1 20); do
                echo "echo unique_line_${i}"
            done
        } > "${GIT_TEST_REPO}/${f}"
    done
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add files"

    git_test_repo_run "REFACTOR_OVERSIZED_FILE_LINES='10' REFACTOR_DUP_MIN_LINES='50' bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '[.hints[].path] | unique == ["normal.sh"]' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_refactor.sh keeps legacy-encoded text files in the scan" {
    mkdir -p "${GIT_TEST_REPO}/scripts"
    seq 1 12 | sed 's/^/echo \xff\xfe_/' > "${GIT_TEST_REPO}/scripts/legacy.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "add a file with invalid UTF-8"

    git_test_repo_run "REFACTOR_SCAN_GLOBS='scripts/**' REFACTOR_OVERSIZED_FILE_LINES='5' LC_ALL=C.UTF-8 bash '${TARGET_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '[.hints[] | select(.kind == "oversized_unit")] | length == 1' <<< "${output}"
    [ "$status" -eq 0 ]
}
