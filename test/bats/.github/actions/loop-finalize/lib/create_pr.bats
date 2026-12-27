#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

bats_require_minimum_version 1.5.0

# Tests for .github/actions/loop-finalize/lib/create_pr.sh
#
# Use cases:
# - create_pr exits cleanly after PR creation (EXIT trap must not reference local scope)
# - create_pr keeps gh stderr notices out of the PR url
# - create_pr records redacted failure when gh pr create fails
# - create_pr threads OUTCOME into the rendered PR body loop meta block
# - ci-sweeper Failure context comes from the handoff-resolved detect JSON (no inline input)
# - PR_LABELS adds --label; AGENT_ENGINE reaches the loop meta block
# - PR_LABELS entries are created before the PR when missing, and a failed label create stops before gh pr create
# - PR_LABELS with several names passes one trimmed --label per name

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/gh_mock.bash"

setup() {
    local candidate

    mock_gh_setup
    HANDOFF_DIR="${BATS_TEST_TMPDIR}/loop-handoff"

    mock_gh_write << 'EOF'
#!/bin/bash
if [[ "$1" == "pr" && "$2" == "create" ]]; then
    if [[ -n ${GH_ARGV_FILE:-} ]]; then
        printf '%s\n' "$*" > "${GH_ARGV_FILE}"
    fi
    if [[ -n ${GH_BODY_CAPTURE_FILE:-} ]]; then
        while [[ $# -gt 0 ]]; do
            if [[ "$1" == "--body-file" ]]; then
                cp "$2" "${GH_BODY_CAPTURE_FILE}"
                break
            fi
            shift
        done
    fi
    if [[ "${GH_PR_CREATE_FAIL:-}" == "1" ]]; then
        echo "error: x-access-token:ghp_[REDACTED:GitHub token] denied" >&2
        exit 1
    fi
    if [[ "${GH_PR_CREATE_NOISE:-}" == "1" ]]; then
        echo "warning: a new gh version is available" >&2
    fi
    echo "https://github.com/example/repo/pull/42"
    exit 0
fi
if [[ "$1" == "label" && "$2" == "create" ]]; then
    if [[ -n ${GH_LABEL_LOG:-} ]]; then
        printf '%s\n' "$*" >> "${GH_LABEL_LOG}"
    fi
    if [[ "${GH_LABEL_CREATE_FAIL:-}" == "1" ]]; then
        echo "HTTP 403: Resource not accessible by integration" >&2
        exit 1
    fi
    exit 0
fi
if [[ "$1" == "pr" && "$2" == "view" ]]; then
    echo "HTTP 502: Bad Gateway" >&2
    exit 1
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF

    bats_source_rel ".github/actions/lib/loop/_all.sh"
    candidate='{"target_json":{"key":"integration:main"},"prompt":"p","verifier_context":"","result":{"failures":[]}}'
    handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"
}

teardown() {
    mock_gh_teardown
}

@test "create_pr exits cleanly after successful PR creation" {
    local script

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    [[ $output == *"https://github.com/example/repo/pull/42"* ]]
}

@test "create_pr keeps gh stderr notices out of the PR url" {
    local script out
    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    out="${BATS_TEST_TMPDIR}/github_output"
    : > "${out}"
    export AGENT_BRANCH="loop/test-branch"
    export GH_PR_CREATE_NOISE="1"
    export GITHUB_OUTPUT="${out}"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    grep -qxF 'url=https://github.com/example/repo/pull/42' "${out}"
    # The number comes from the URL: a failing gh pr view must not lose the created PR.
    grep -qxF 'number=42' "${out}"
}

@test "create_pr records redacted failure when gh pr create fails" {
    local script failure_file

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    failure_file="${BATS_TEST_TMPDIR}/failure.json"
    export AGENT_BRANCH="loop/test-branch"
    export GH_PR_CREATE_FAIL="1"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_FAILURE_FILE="${failure_file}"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 1 ]
    [ -f "${failure_file}" ]
    [ "$(jq -r '.failure_stage' "${failure_file}")" = "finalize_pr" ]
    [[ "$(jq -r '.failure_message' "${failure_file}")" == *"[REDACTED]"* ]]
    [[ "$(jq -r '.failure_message' "${failure_file}")" != *"ghp_"* ]]
}

@test "create_pr passes --draft when PR_DRAFT=true" {
    local script

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    export GH_ARGV_FILE="${BATS_TEST_TMPDIR}/gh-argv"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_DRAFT="true"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    grep -q -- '--draft' "${GH_ARGV_FILE}"
}

@test "create_pr omits --draft when PR_DRAFT unset or false" {
    local script

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    export GH_ARGV_FILE="${BATS_TEST_TMPDIR}/gh-argv"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_DRAFT="false"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    run ! grep -q -- '--draft' "${GH_ARGV_FILE}"
}

@test "create_pr defaults empty PR_TITLE to action fallback" {
    local script argv_file

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    argv_file="${BATS_TEST_TMPDIR}/gh_argv"
    export GH_ARGV_FILE="${argv_file}"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    unset PR_TITLE
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    grep -q -- '--title chore: automated update (loop)' "${argv_file}" || grep -q -- 'chore: automated update (loop)' "${argv_file}"
}

@test "create_pr composes changed-file blob links against AGENT_BRANCH" {
    local script body_file

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    body_file="${BATS_TEST_TMPDIR}/gh_body"
    export GH_BODY_CAPTURE_FILE="${body_file}"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":["docs/a.md"],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main","from":{"branch":"main"},"to":{"branch":"main"}}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    grep -q -- 'blob/loop/test-branch/docs/a.md' "${body_file}"
    run ! grep -q -- 'blob/main/docs/a.md' "${body_file}"
}

@test "create_pr passes PR_LABELS as --label and AGENT_ENGINE into the body" {
    local script body_file

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    body_file="${BATS_TEST_TMPDIR}/gh_body"
    export GH_ARGV_FILE="${BATS_TEST_TMPDIR}/gh-argv"
    export GH_BODY_CAPTURE_FILE="${body_file}"
    export AGENT_BRANCH="loop/test-branch"
    export AGENT_ENGINE="cursor"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_LABELS="loop-automation"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    run sed -E 's/--body-file [^ ]+/--body-file BODY/' "${GH_ARGV_FILE}"
    [ "$output" = "pr create --repo example/repo --base main --head loop/test-branch --title chore: test --body-file BODY --label loop-automation" ]
    grep -qxF -- '| engine | cursor |' "${body_file}"
}

@test "create_pr creates each PR_LABELS entry before gh pr create" {
    local script

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    export GH_LABEL_LOG="${BATS_TEST_TMPDIR}/gh-labels"
    export GH_ARGV_FILE="${BATS_TEST_TMPDIR}/gh-argv"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_LABELS="loop-automation, needs review"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    [ "$(wc -l < "${GH_LABEL_LOG}")" -eq 2 ]
    [[ "$(sed -n 1p "${GH_LABEL_LOG}")" == "label create loop-automation --repo example/repo "* ]]
    [[ "$(sed -n 2p "${GH_LABEL_LOG}")" == "label create needs review --repo example/repo "* ]]
}

@test "create_pr stops before gh pr create when a label cannot be created" {
    local script

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    export GH_LABEL_CREATE_FAIL=1
    export GH_ARGV_FILE="${BATS_TEST_TMPDIR}/gh-argv"
    export LOOP_FAILURE_FILE="${BATS_TEST_TMPDIR}/failure.json"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main"
    export PR_BODY="Automated update"
    export PR_LABELS="loop-automation"
    export PR_TITLE="chore: test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"integration:main"}'

    run bash "${script}"
    [ "$status" -eq 1 ]
    [ ! -f "${GH_ARGV_FILE}" ]
    grep -q 'loop-automation' "${LOOP_FAILURE_FILE}"
}

@test "create_pr renders ci-sweeper Failure context from the handoff detect result" {
    local script body_file candidate

    script="$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    body_file="${BATS_TEST_TMPDIR}/gh_body"
    candidate='{"target_json":{"key":"pull_request:7"},"prompt":"p","verifier_context":"","result":{"failures":[{"workflow_name":"ci","job_name":"unit","failure_type":"test","reason":"handoff-boom"}]}}'
    handoff_write_bundle "${HANDOFF_DIR}" "${candidate}"
    unset DETECT_RESULT_JSON
    export GH_BODY_CAPTURE_FILE="${body_file}"
    export AGENT_BRANCH="loop/test-branch"
    export GITHUB_TOKEN="test-token"
    export GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="pull_request:7"
    export LOOP_HANDOFF_DIR="${HANDOFF_DIR}"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="feature/x"
    export PR_BODY="Automated update"
    export PR_TITLE="fix(ci): test"
    export SKIP_REASON="none"
    export TARGET_JSON='{"key":"pull_request:7"}'

    run bash "${script}"
    [ "$status" -eq 0 ]
    grep -qx -- '## Failure context' "${body_file}"
    grep -q -- 'handoff-boom' "${body_file}"
}

@test "create_pr passes one trimmed --label per PR_LABELS entry" {
    export GH_ARGV_FILE="${BATS_TEST_TMPDIR}/gh-argv" GH_LABEL_LOG="${BATS_TEST_TMPDIR}/labels"
    export AGENT_BRANCH="loop/test-branch" GITHUB_TOKEN="test-token" GITHUB_REPOSITORY="example/repo"
    export HANDOFF_KEY="integration:main" LOOP_HANDOFF_DIR="${HANDOFF_DIR}" SKIP_REASON="none"
    export NOTIFY_CONTEXT_JSON='{"changed_files":[],"agent_report_summary":"done"}'
    export PR_BASE_BRANCH="main" PR_BODY="Automated update" PR_TITLE="chore: test" TARGET_JSON='{"key":"integration:main"}'
    export PR_LABELS="loop-automation, needs review,"

    run bash "$(bats_workspace_root)/.github/actions/loop-finalize/lib/create_pr.sh"
    [ "$status" -eq 0 ]
    [[ "$(cat "${GH_ARGV_FILE}")" == *" --label loop-automation --label needs review" ]]
    [ "$(grep -c '^label create ' "${GH_LABEL_LOG}")" -eq 2 ]
}
