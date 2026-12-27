#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-execute/lib/notify_context.sh

# Use cases:
# - build_fix_summary falls back for invalid json
# - build_fix_summary formats job and workflow from failures
# - extract_agent_report_overview takes ## Overview until next H2
# - main parses agent_report_overview from status dir
# - main includes changed files when has_changes is true
# - main includes changed files when origin base ref is missing
# - main parses agent_report_summary from status dir
# - main parses agent_summary from status dir
# - main writes notify_context_json without changes
# - main resolves fix_summary from loop-handoff artifact when inline detect JSON is empty
# - main records notify_context failure when inline detect JSON is invalid
# - parse_agent_summary extracts block after marker
# - parse_agent_summary returns empty when file missing
# - redact_sensitive_text redacts github tokens
# - text_truncate preserves short input
# - text_truncate truncates long input
# - main records a changed file with a non-ASCII path unquoted, with and without the origin base ref
# - main lists both paths of a rename
# - main warns and records no changed files when git cannot list them

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

NOTIFY_CONTEXT_SCRIPT="$(bats_workspace_root)/.github/actions/loop-execute/lib/notify_context.sh"

notify_context_git_setup() {
    local bare
    git_test_repo_setup
    git -C "${GIT_TEST_REPO}" checkout -q -b main
    printf 'base\n' > "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: base"
    bare="${BATS_TEST_TMPDIR}/origin.git"
    rm -rf "${bare}"
    git init -q --bare "${bare}"
    git -C "${GIT_TEST_REPO}" remote add origin "${bare}"
    git -C "${GIT_TEST_REPO}" push -q -u origin main
}

setup() {
    bats_source_rel ".github/actions/loop-execute/lib/notify_context.sh"
    GITHUB_OUTPUT="$(mktemp)"
    STATUS_DIR=""
    DETECT_RESULT_JSON="{}"
    HAS_CHANGES="false"
}

teardown() {
    rm -f "${GITHUB_OUTPUT:-}"
}

@test "build_fix_summary falls back for invalid json" {
    run build_fix_summary "not-json"
    [ "$status" -eq 0 ]
    [ "$output" = "Loop automated fix" ]
}

@test "build_fix_summary formats job and workflow from failures" {
    local detect_json
    detect_json='{"failures":[{"job_name":"lint","workflow_name":"on-ci-push"}],"workflow_name":"ignored"}'
    run build_fix_summary "${detect_json}"
    [ "$status" -eq 0 ]
    [ "$output" = "Address CI failure in lint (on-ci-push)" ]
}

@test "extract_agent_report_overview takes ## Overview until next H2" {
    local f
    f="${BATS_TEST_TMPDIR}/agent-output.txt"
    cat > "$f" << 'EOF'
noise
## Overview
Docs drift scan found stale nav entries.

## Summary
- **Outcome:** fixed

## Ignored
- none
EOF
    run extract_agent_report_overview "$f"
    [ "$status" -eq 0 ]
    [[ $output == *"stale nav"* ]]
    [[ $output != *"## Summary"* ]]
    [[ $output != *"## Overview"* ]]
}

@test "extract_agent_report_summary takes ## Summary until next H2" {
    local f
    f="${BATS_TEST_TMPDIR}/agent-output.txt"
    cat > "$f" << 'EOF'
noise
## Summary
- **Root cause:** MD001
- **Outcome:** fixed

## Ignored
- none
EOF
    run extract_agent_report_summary "$f"
    [ "$status" -eq 0 ]
    [[ $output == *"Root cause"* ]]
    [[ $output != *"## Ignored"* ]]
    [[ $output != *"## Summary"* ]]
}

@test "main includes changed files when has_changes is true" {
    local json detect_file
    notify_context_git_setup
    printf 'change\n' >> "${GIT_TEST_REPO}/file.txt"
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf 'extra\n' > "${GIT_TEST_REPO}/docs/a.md"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "fix: change"

    GITHUB_OUTPUT="$(mktemp)"
    detect_file="$(mktemp)"
    printf '%s\n' '{"failures":[{"job_name":"test","workflow_name":"ci"}]}' > "${detect_file}"

    run env \
        HAS_CHANGES=true \
        WORKTREE_PATH="${GIT_TEST_REPO}" \
        BASE_BRANCH=main \
        DETECT_RESULT_JSON="$(cat "${detect_file}")" \
        GITHUB_OUTPUT="${GITHUB_OUTPUT}" \
        STATUS_DIR= \
        bash "${NOTIFY_CONTEXT_SCRIPT}"
    [ "$status" -eq 0 ]

    json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
    run jq -e '
      (.changed_files | index("file.txt") != null)
      and (.changed_files | index("docs/a.md") != null)
      and (.fix_summary == "Address CI failure in test (ci)")
      and (.diff_stat | length) > 0
      and (.baseline_ref | length) > 0
    ' <<< "${json}"
    [ "$status" -eq 0 ]
    rm -f "${detect_file}"
}

@test "main includes changed files when origin base ref is missing" {
    local json
    notify_context_git_setup
    printf 'change\n' >> "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "fix: change"
    # BASE_BRANCH not on origin → fetch miss. Old code fell back to HEAD and
    # produced changed_files=[]; fix must use HEAD^ / local diff.

    GITHUB_OUTPUT="$(mktemp)"
    run env \
        HAS_CHANGES=true \
        WORKTREE_PATH="${GIT_TEST_REPO}" \
        BASE_BRANCH=does-not-exist \
        DETECT_RESULT_JSON='{"failures":[{"job_name":"lint","workflow_name":"ci"}]}' \
        GITHUB_OUTPUT="${GITHUB_OUTPUT}" \
        STATUS_DIR= \
        bash "${NOTIFY_CONTEXT_SCRIPT}"
    [ "$status" -eq 0 ]

    json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
    run jq -e '(.changed_files | index("file.txt") != null) and (.diff_stat | length) > 0' <<< "${json}"
    [ "$status" -eq 0 ]
}

@test "main parses agent_report_overview from status dir" {
    local status_dir json
    notify_context_git_setup
    status_dir="${BATS_TEST_TMPDIR}/status"
    mkdir -p "${status_dir}/attempt-1"
    cat > "${status_dir}/attempt-1/agent-output.txt" << 'EOF'
noise before
## Overview
CI failed on MD001; fixed heading in docs/foo.md.

## Summary
- **Outcome:** fixed
EOF

    GITHUB_OUTPUT="$(mktemp)"
    run bash -c "HAS_CHANGES='false' WORKTREE_PATH='${GIT_TEST_REPO}' BASE_BRANCH='main' DETECT_RESULT_JSON='{}' GITHUB_OUTPUT='${GITHUB_OUTPUT}' STATUS_DIR='${status_dir}' bash '${NOTIFY_CONTEXT_SCRIPT}'"
    [ "$status" -eq 0 ]

    json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
    run jq -er '.agent_report_overview' <<< "${json}"
    [ "$status" -eq 0 ]
    [[ $output == *"MD001"* ]]
}

@test "main parses agent_report_summary from status dir" {
    local status_dir json
    notify_context_git_setup
    status_dir="${BATS_TEST_TMPDIR}/status"
    mkdir -p "${status_dir}/attempt-1"
    cat > "${status_dir}/attempt-1/agent-output.txt" << 'EOF'
noise before
## Summary
- **Root cause:** MD001
- **Outcome:** fixed

## Ignored
- none
EOF

    GITHUB_OUTPUT="$(mktemp)"
    run bash -c "HAS_CHANGES='false' WORKTREE_PATH='${GIT_TEST_REPO}' BASE_BRANCH='main' DETECT_RESULT_JSON='{}' GITHUB_OUTPUT='${GITHUB_OUTPUT}' STATUS_DIR='${status_dir}' bash '${NOTIFY_CONTEXT_SCRIPT}'"
    [ "$status" -eq 0 ]

    json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
    run jq -er '.agent_report_summary' <<< "${json}"
    [ "$status" -eq 0 ]
    [[ $output == *"Root cause"* ]]
    [[ $output != *"## Ignored"* ]]
}

@test "main parses agent_summary from status dir" {
    local status_dir json
    notify_context_git_setup
    status_dir="${BATS_TEST_TMPDIR}/status"
    mkdir -p "${status_dir}/attempt-1"
    cat > "${status_dir}/attempt-1/agent-output.txt" << 'EOF'
noise before
<!-- loop-agent-summary:v1 -->
Fixed the lint job by updating the allowlist.
```
ignored fence
EOF

    GITHUB_OUTPUT="$(mktemp)"
    run bash -c "HAS_CHANGES='false' WORKTREE_PATH='${GIT_TEST_REPO}' BASE_BRANCH='main' DETECT_RESULT_JSON='{}' GITHUB_OUTPUT='${GITHUB_OUTPUT}' STATUS_DIR='${status_dir}' bash '${NOTIFY_CONTEXT_SCRIPT}'"
    [ "$status" -eq 0 ]

    json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
    run jq -er '.agent_summary' <<< "${json}"
    [ "$status" -eq 0 ]
    [[ $output == *"Fixed the lint job"* ]]
}

@test "main resolves fix_summary from loop-handoff artifact when inline detect JSON is empty" {
    local candidate handoff_dir json

    notify_context_git_setup
    handoff_dir="${BATS_TEST_TMPDIR}/loop-handoff-notify"
    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{"failures":[{"job_name":"lint","workflow_name":"on-ci-push"}]}}'
    bats_source_rel ".github/actions/lib/loop/_all.sh"
    handoff_write_bundle "${handoff_dir}" "${candidate}"

    GITHUB_OUTPUT="$(mktemp)"
    run env \
        HAS_CHANGES=false \
        WORKTREE_PATH="${GIT_TEST_REPO}" \
        BASE_BRANCH=main \
        DETECT_RESULT_JSON="{}" \
        LOOP_HANDOFF_DIR="${handoff_dir}" \
        HANDOFF_KEY="integration:main" \
        GITHUB_OUTPUT="${GITHUB_OUTPUT}" \
        STATUS_DIR= \
        bash "${NOTIFY_CONTEXT_SCRIPT}"
    [ "$status" -eq 0 ]

    json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
    run jq -e '.fix_summary == "Address CI failure in lint (on-ci-push)"' <<< "${json}"
    [ "$status" -eq 0 ]
}

@test "main records notify_context failure when inline detect JSON is invalid" {
    local status_dir

    notify_context_git_setup
    status_dir="${BATS_TEST_TMPDIR}/status"
    mkdir -p "${status_dir}"
    GITHUB_OUTPUT="$(mktemp)"

    run env \
        HAS_CHANGES=false \
        WORKTREE_PATH="${GIT_TEST_REPO}" \
        BASE_BRANCH=main \
        DETECT_RESULT_JSON="not-json" \
        LOOP_HANDOFF_DIR="" \
        HANDOFF_KEY="" \
        GITHUB_OUTPUT="${GITHUB_OUTPUT}" \
        STATUS_DIR="${status_dir}" \
        bash "${NOTIFY_CONTEXT_SCRIPT}"
    [ "$status" -eq 1 ]
    [ -f "${status_dir}/failure.json" ]
    [ "$(jq -r '.failure_stage' "${status_dir}/failure.json")" = "notify_context" ]
}

@test "main writes notify_context_json without changes" {
    local json
    notify_context_git_setup

    GITHUB_OUTPUT="$(mktemp)"
    run bash -c "HAS_CHANGES='false' WORKTREE_PATH='${GIT_TEST_REPO}' BASE_BRANCH='main' DETECT_RESULT_JSON='{}' GITHUB_OUTPUT='${GITHUB_OUTPUT}' STATUS_DIR='' bash '${NOTIFY_CONTEXT_SCRIPT}'"
    [ "$status" -eq 0 ]

    json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
    run jq -e '
      .changed_files == []
      and .diff_stat == ""
      and .fix_summary == "Address CI failure in CI (workflow)"
      and .agent_summary == ""
      and .agent_report_summary == ""
      and .agent_report_overview == ""
      and (.baseline_ref | length) > 0
    ' <<< "${json}"
    [ "$status" -eq 0 ]
}

@test "parse_agent_summary extracts block after marker" {
    local tmpf
    tmpf="$(mktemp)"
    cat > "${tmpf}" << 'EOF'
preamble
<!-- loop-agent-summary:v1 -->
summary line one
summary line two
```
code
EOF
    run parse_agent_summary "${tmpf}"
    [ "$status" -eq 0 ]
    [[ $output == *"summary line one"* ]]
    [[ $output == *"summary line two"* ]]
    [[ $output != *"code"* ]]
    rm -f "${tmpf}"
}

@test "parse_agent_summary returns empty when file missing" {
    run parse_agent_summary "${BATS_TEST_TMPDIR}/missing-agent-output.txt"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "redact_sensitive_text redacts github tokens" {
    run redact_sensitive_text "token=gha_abcdefghijklmnopqrstuvwxyz" # pragma: allowlist secret
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"gha_abcdefghijklmnopqrstuvwxyz"* ]] # pragma: allowlist secret
}

@test "text_truncate preserves short input" {
    run text_truncate "short" 10
    [ "$status" -eq 0 ]
    [ "$output" = "short" ]
}

@test "text_truncate truncates long input" {
    run text_truncate "abcdefghij" 4
    [ "$status" -eq 0 ]
    [ "$output" = "abcd" ]
}

@test "main fails when detect result json is invalid" {
    notify_context_git_setup
    GITHUB_OUTPUT="$(mktemp)"
    run env \
        HAS_CHANGES=false \
        WORKTREE_PATH="${GIT_TEST_REPO}" \
        BASE_BRANCH=main \
        DETECT_RESULT_JSON="not-json" \
        GITHUB_OUTPUT="${GITHUB_OUTPUT}" \
        STATUS_DIR= \
        bash "${NOTIFY_CONTEXT_SCRIPT}"
    [ "$status" -eq 1 ]
    [[ $output == *"detect result JSON is invalid"* ]]
}

@test "main records a changed file with a non-ASCII path unquoted" {
    local base json
    notify_context_git_setup
    git -C "${GIT_TEST_REPO}" config core.quotePath true
    printf 'x\n' > "${GIT_TEST_REPO}/日本.md"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "docs: add"

    for base in main does-not-exist; do
        : > "${GITHUB_OUTPUT}"
        run env HAS_CHANGES=true WORKTREE_PATH="${GIT_TEST_REPO}" BASE_BRANCH="${base}" DETECT_RESULT_JSON='{}' \
            GITHUB_OUTPUT="${GITHUB_OUTPUT}" STATUS_DIR= bash "${NOTIFY_CONTEXT_SCRIPT}"
        [ "$status" -eq 0 ]
        json="$(awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}")"
        jq -e '.changed_files | index("日本.md") != null' <<< "${json}"
    done
}

@test "main records both paths of a rename" {
    notify_context_git_setup
    git -C "${GIT_TEST_REPO}" mv file.txt renamed.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: rename"

    run env HAS_CHANGES=true WORKTREE_PATH="${GIT_TEST_REPO}" BASE_BRANCH=main DETECT_RESULT_JSON='{}' \
        GITHUB_OUTPUT="${GITHUB_OUTPUT}" STATUS_DIR= bash "${NOTIFY_CONTEXT_SCRIPT}"
    [ "$status" -eq 0 ]
    awk '/^notify_context_json<</{found=1;next} found{if($0 ~ /^NOTIFY_CONTEXT_/) exit; print}' "${GITHUB_OUTPUT}" \
        | jq -e '.changed_files | sort == ["file.txt", "renamed.txt"]'
}

@test "main warns when the changed files cannot be listed" {
    notify_context_git_setup
    # An unrelated history has no merge base, so "origin/main...HEAD" fails
    git -C "${GIT_TEST_REPO}" checkout -q --orphan unrelated
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: unrelated"

    run env HAS_CHANGES=true WORKTREE_PATH="${GIT_TEST_REPO}" BASE_BRANCH=main DETECT_RESULT_JSON='{}' \
        GITHUB_OUTPUT="${GITHUB_OUTPUT}" STATUS_DIR= bash "${NOTIFY_CONTEXT_SCRIPT}"
    [ "$status" -eq 0 ]
    [[ ${output} == *"changed files could not be listed"* ]]
}
