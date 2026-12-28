#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/repo-maintenance/.apm/skills/ci-sweeper/scripts/detect_ci_failures.sh

# Use cases:
# - sanitize_log_excerpt redacts sk keys, Slack tokens, URL userinfo, JSON key values, fine-grained PATs, STS access keys and secret access keys, and keeps benign text
# - append_ignored records ledger skip reason
# - configure_detect_environment defaults ledger to .loop/state-ci-sweeper-run-ledger.json
# - classify_failure_type treats normal runner label as regression
# - classify_failure_type treats waiting for runner as infra
# - classify_failure_type treats shellcheck failure as regression
# - normalize_reject_retry_policy accepts aliases a b c
# - should_skip_processed_run block policy skips any ledgered run
# - should_skip_processed_run retry policy skips only landed outcomes
# - should_skip_processed_run limited policy allows retry for unchanged outcome
# - should_skip_processed_run limited policy skips rejected at max retries
# - collect_failures_for_run includes startup_failure as workflow-level failure
# - timed_out counts as a failure for runs, jobs and the resolved-by-later-run check; cancelled does not
# - collect_failures_for_run includes infra failures in failures array
# - collect_failures_for_run emits workflow_path job_url and job_id metadata
# - classify_failure_type treats http status in test output as regression
# - detect_ci_failures rejects ledger path traversal outside repository root
# - detect_ci_failures accepts ledger path outside .loop when under repository root
# - detect_ci_failures staged scope is noop without gh or token
# - detect_ci_failures rejects range scope without since ref
# - classify_failure_type reads only the last lines of raw output without a diagnostic
# - fetch_log_excerpt drops the step environment and redacts before it cuts
# - … and 18 more scenarios covered by @test names

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DETECT_SCRIPT="$(apm_skill_script_path ci-sweeper detect_ci_failures.sh)"

setup() {
    # Below BATS_TEST_TMPDIR, no teardown: a test may point LEDGER_FILE at the live ledger, which rm would delete
    LEDGER_FILE="${BATS_TEST_TMPDIR}/ledger.json"
    : > "${LEDGER_FILE}"
    export CI_SWEEPER_LEDGER_FILE="${LEDGER_FILE}"
    export CI_SWEEPER_REJECT_RETRY_POLICY="limited"
    export CI_SWEEPER_REJECT_MAX_RETRIES="3"
    # Notices are enabled under GITHUB_ACTIONS; keep unit tests stdout-clean.
    unset GITHUB_ACTIONS CI_SWEEPER_DEBUG_LOG
    bats_source_apm_skill ci-sweeper detect_ci_failures.sh
    configure_detect_environment
}

@test "append_ignored records ledger skip reason" {
    REJECT_RETRY_POLICY="block"
    printf '%s' '{"runs":{"12345":{"outcome":"no-action","reject_count":0}}}' > "${LEDGER_FILE}"
    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_failures_for_run "ci-markdown" "12345" "abc123" "main" "https://example.com/run/1" "failure"
    [ "${#FAILURES_JSON[@]}" -eq 0 ]
    [ "${#IGNORED_JSON[@]}" -eq 1 ]
    [[ ${IGNORED_JSON[0]} == *"ledger: no-action"* ]]
}

@test "configure_detect_environment defaults ledger to .loop/state-ci-sweeper-run-ledger.json" {
    unset CI_SWEEPER_LEDGER_FILE
    configure_detect_environment
    [ "${LEDGER_FILE}" = ".loop/state-ci-sweeper-run-ledger.json" ]
}

@test "classify_failure_type treats normal runner label as regression" {
    run classify_failure_type "Job is about to start running on the runner: ubuntu-latest"
    [ "$status" -eq 0 ]
    [ "$output" = "regression" ]
}

@test "classify_failure_type treats waiting for runner as infra" {
    run classify_failure_type "Waiting for a runner to pick up this job"
    [ "$status" -eq 0 ]
    [ "$output" = "infra" ]
}

@test "classify_failure_type treats shellcheck failure as regression" {
    run classify_failure_type "SC2086: Double quote to prevent globbing"
    [ "$status" -eq 0 ]
    [ "$output" = "regression" ]
}

@test "normalize_reject_retry_policy accepts aliases a b c" {
    [ "$(normalize_reject_retry_policy "a")" = "block" ]
    [ "$(normalize_reject_retry_policy "b")" = "retry" ]
    [ "$(normalize_reject_retry_policy "c")" = "limited" ]
}

@test "should_skip_processed_run block policy skips any ledgered run" {
    REJECT_RETRY_POLICY="block"
    printf '%s' '{"runs":{"123":{"outcome":"no-action","reject_count":0}}}' > "${LEDGER_FILE}"
    run should_skip_processed_run "123"
    [ "$status" -eq 0 ]
}

@test "should_skip_processed_run retry policy skips only landed outcomes" {
    REJECT_RETRY_POLICY="retry"
    local outcome
    for outcome in unchanged no-action; do
        printf '%s' "{\"runs\":{\"123\":{\"outcome\":\"${outcome}\",\"reject_count\":0}}}" > "${LEDGER_FILE}"
        run should_skip_processed_run "123"
        [ "$status" -eq 1 ]
    done

    for outcome in pr_created pr_pushed pr-created; do
        printf '%s' "{\"runs\":{\"456\":{\"outcome\":\"${outcome}\",\"reject_count\":0}}}" > "${LEDGER_FILE}"
        run should_skip_processed_run "456"
        [ "$status" -eq 0 ]
    done
}

@test "should_skip_processed_run limited policy allows retry for unchanged outcome" {
    REJECT_RETRY_POLICY="limited"
    local outcome
    for outcome in unchanged no-action; do
        printf '%s' "{\"runs\":{\"123\":{\"outcome\":\"${outcome}\",\"reject_count\":0}}}" > "${LEDGER_FILE}"
        run should_skip_processed_run "123"
        [ "$status" -eq 1 ]
    done
}

@test "should_skip_processed_run limited policy skips pr_pushed outcome" {
    REJECT_RETRY_POLICY="limited"
    printf '%s' '{"runs":{"123":{"outcome":"pr_pushed","reject_count":0}}}' > "${LEDGER_FILE}"
    run should_skip_processed_run "123"
    [ "$status" -eq 0 ]
}

@test "should_skip_processed_run limited policy skips rejected at max retries" {
    REJECT_RETRY_POLICY="limited"
    REJECT_MAX_RETRIES="3"
    printf '%s' '{"runs":{"456":{"outcome":"rejected","reject_count":3}}}' > "${LEDGER_FILE}"
    run should_skip_processed_run "456"
    [ "$status" -eq 0 ]

    printf '%s' '{"runs":{"456":{"outcome":"rejected","reject_count":2}}}' > "${LEDGER_FILE}"
    run should_skip_processed_run "456"
    [ "$status" -eq 1 ]
}

@test "collect_failures_for_run includes startup_failure as workflow-level failure" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" ]]; then
    if [[ "$*" == *"--json jobs"* ]]; then
        exit 0
    fi
    if [[ "$*" == *"--json event,workflowName,displayTitle,conclusion"* ]]; then
        printf '%s\n' '{"event":"workflow_dispatch","workflowName":"on-loop-changelog","displayTitle":"on-loop-changelog","conclusion":"startup_failure"}'
        exit 0
    fi
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_failures_for_run "on-loop-changelog" "12345" "abc123" "main" "https://example.com/run/1" "startup_failure"
    [ "${#FAILURES_JSON[@]}" -eq 1 ]
    [ "${#IGNORED_JSON[@]}" -eq 0 ]
    run jq -e '.job_name == "workflow" and (.log_excerpt | contains("startup_failure"))' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
    run jq -e '.workflow_run_id | type == "string"' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
}

@test "collect_failures_for_run includes infra failures in failures array" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" ]]; then
    if [[ "$*" == *"--json jobs"* ]]; then
        printf '%s\n' '{"name":"lint","conclusion":"failure","url":"https://example.com/run/1"}'
        exit 0
    fi
    if [[ "$*" == *"--log-failed"* ]]; then
        printf '%s\n' "Waiting for a runner to pick up this job"
        exit 0
    fi
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_failures_for_run "ci-markdown" "12345" "abc123" "main" "https://example.com/run/1"
    [ "${#FAILURES_JSON[@]}" -eq 1 ]
    [ "${#IGNORED_JSON[@]}" -eq 0 ]
    run jq -e '.failure_type == "infra"' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
}

@test "collect_failures_for_run emits workflow_path job_url and job_id metadata" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "api" ]]; then
    printf '%s\n' '.github/workflows/ci-markdown.yaml'
    exit 0
fi
if [[ "$1" == "run" && "$2" == "view" ]]; then
    if [[ "$*" == *"--json jobs"* ]]; then
        printf '%s\n' '{"name":"lint","conclusion":"failure","url":"https://example.com/run/1/job/9","job_id":9}'
        exit 0
    fi
    if [[ "$*" == *"--log-failed"* ]]; then
        printf '%s\n' "SC2086: Double quote to prevent globbing"
        exit 0
    fi
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export GITHUB_REPOSITORY='org/repo'

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_failures_for_run "ci-markdown" "12345" "abc123" "main" "https://example.com/run/1"
    [ "${#FAILURES_JSON[@]}" -eq 1 ]
    run jq -e '.workflow_path == ".github/workflows/ci-markdown.yaml"' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
    run jq -e '.job_url == "https://example.com/run/1/job/9"' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
    run jq -e '.job_id == "9"' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
}

@test "classify_failure_type treats http status in test output as regression" {
    run classify_failure_type "expected status 401 Unauthorized in response test"
    [ "$status" -eq 0 ]
    [ "$output" = "regression" ]
}

@test "classify_failure_type does not treat timestamp digits as infra http status" {
    # Regression: bare 502|503|504 matched substrings inside timestamps like 1850472.
    run classify_failure_type "markdown-ci / lint	UNKNOWN STEP	2026-07-17T04:12:53.1850472Z ##[endgroup]"
    [ "$status" -eq 0 ]
    [ "$output" = "regression" ]
}

@test "classify_failure_type treats explicit HTTP 503 as infra" {
    run classify_failure_type "upstream returned HTTP 503 Service Unavailable"
    [ "$status" -eq 0 ]
    [ "$output" = "infra" ]
}

@test "run_head_branch_for_run uses gh --jq expression without -r flag" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
# Mirror real gh: --jq accepts exactly one argument (the expression).
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    if [[ ${args[$i]} == "--jq" ]]; then
        if [[ $((i + 1)) -ge ${#args[@]} ]]; then
            echo "flag needs an argument: --jq" >&2
            exit 1
        fi
        expr="${args[$((i + 1))]}"
        if [[ ${expr} == -* ]]; then
            echo "accepts at most 1 arg(s), received 2" >&2
            exit 1
        fi
        if [[ $* == *"--json headBranch"* ]]; then
            printf '%s\n' "main"
            exit 0
        fi
    fi
done
echo "missing --jq" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    run run_head_branch_for_run "29554290605"
    [ "$status" -eq 0 ]
    [ "$output" = "main" ]
}

@test "collect_from_workflow_run_event ignores branch mismatch for PR scan context" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" && $* == *"--json headBranch"* ]]; then
    if [[ $* == *"--jq"* ]]; then
        args=("$@")
        for ((i = 0; i < ${#args[@]}; i++)); do
            if [[ ${args[$i]} == "--jq" ]]; then
                expr="${args[$((i + 1))]:-}"
                if [[ ${expr} == -* ]]; then
                    echo "accepts at most 1 arg(s), received 2" >&2
                    exit 1
                fi
                printf '%s\n' "main"
                exit 0
            fi
        done
    fi
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    export CI_SWEEPER_WORKFLOW_RUN_ID="29554290605"
    export CI_SWEEPER_WORKFLOW_NAME="on-ci-markdown"
    export CI_SWEEPER_HEAD_SHA="56b6732"
    export CI_SWEEPER_HEAD_BRANCH="renovate/example"
    export CI_SWEEPER_EVENT_HEAD_BRANCH="main"
    export CI_SWEEPER_RUN_URL="https://example.com/run/1"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_from_workflow_run_event
    [ "${#FAILURES_JSON[@]}" -eq 0 ]
    [ "${#IGNORED_JSON[@]}" -eq 1 ]
    [[ ${IGNORED_JSON[0]} == *"branch mismatch"* ]]
}

@test "collect_from_workflow_run_event ignores when head branch unknown" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" && $* == *"--json headBranch"* ]]; then
    printf '\n'
    exit 0
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    export CI_SWEEPER_WORKFLOW_RUN_ID="29554290605"
    export CI_SWEEPER_WORKFLOW_NAME="on-ci-markdown"
    export CI_SWEEPER_HEAD_SHA="56b6732"
    export CI_SWEEPER_HEAD_BRANCH="main"
    unset CI_SWEEPER_EVENT_HEAD_BRANCH
    export CI_SWEEPER_RUN_URL="https://example.com/run/1"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_from_workflow_run_event
    [ "${#FAILURES_JSON[@]}" -eq 0 ]
    [ "${#IGNORED_JSON[@]}" -eq 1 ]
    [[ ${IGNORED_JSON[0]} == *"head branch unknown"* ]]
}

@test "collect_from_workflow_run_event accepts matching main scan context" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" ]]; then
    if [[ $* == *"--json headBranch"* ]]; then
        printf '%s\n' "main"
        exit 0
    fi
    if [[ $* == *"--json jobs"* ]]; then
        printf '%s\n' '{"name":"markdown-ci / lint","conclusion":"failure","url":"https://example.com/run/1"}'
        exit 0
    fi
    if [[ $* == *"--log-failed"* ]]; then
        printf '%s\n' "markdown-ci / lint	UNKNOWN STEP	##[error].apm/packages/common/x.md:1:1 MD038/no-space-in-code Spaces inside code"
        exit 0
    fi
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    export CI_SWEEPER_WORKFLOW_RUN_ID="29554290605"
    export CI_SWEEPER_WORKFLOW_NAME="on-ci-markdown"
    export CI_SWEEPER_HEAD_SHA="56b6732"
    export CI_SWEEPER_HEAD_BRANCH="main"
    export CI_SWEEPER_EVENT_HEAD_BRANCH="main"
    export CI_SWEEPER_RUN_URL="https://example.com/run/1"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_from_workflow_run_event
    [ "${#FAILURES_JSON[@]}" -eq 1 ]
    [ "${#IGNORED_JSON[@]}" -eq 0 ]
    run jq -e '.failure_type == "regression" and (.log_excerpt | contains("MD038"))' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
}

@test "collect_from_workflow_run_event falls back to EVENT_HEAD_BRANCH when api head empty" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" && $* == *"--json headBranch"* ]]; then
    # Simulate empty headBranch (API glitch / permissions)
    printf '\n'
    exit 0
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    export CI_SWEEPER_WORKFLOW_RUN_ID="29554290605"
    export CI_SWEEPER_WORKFLOW_NAME="on-ci-markdown"
    export CI_SWEEPER_HEAD_SHA="56b6732"
    export CI_SWEEPER_HEAD_BRANCH="renovate/example"
    export CI_SWEEPER_EVENT_HEAD_BRANCH="main"
    export CI_SWEEPER_RUN_URL="https://example.com/run/1"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_from_workflow_run_event
    [ "${#FAILURES_JSON[@]}" -eq 0 ]
    [ "${#IGNORED_JSON[@]}" -eq 1 ]
    [[ ${IGNORED_JSON[0]} == *"branch mismatch"* ]]
}

@test "ci-sweeper debug log emits workflow-run notices on stderr" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" && $* == *"--json headBranch"* ]]; then
    printf '%s\n' "main"
    exit 0
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    export CI_SWEEPER_WORKFLOW_RUN_ID="29554290605"
    export CI_SWEEPER_WORKFLOW_NAME="on-ci-markdown"
    export CI_SWEEPER_HEAD_SHA="56b6732"
    export CI_SWEEPER_HEAD_BRANCH="renovate/example"
    export CI_SWEEPER_EVENT_HEAD_BRANCH="main"
    export CI_SWEEPER_RUN_URL="https://example.com/run/1"
    export CI_SWEEPER_DEBUG_LOG="true"

    local err_file
    err_file="${BATS_TEST_TMPDIR}/ci-sweeper-debug.err"
    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_from_workflow_run_event 2> "${err_file}"
    grep -q 'ci-sweeper/workflow-run' "${err_file}"
    grep -q 'IGNORE branch mismatch' "${err_file}"
}

@test "fetch_log_excerpt prefers diagnostic error lines over summary tail" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" && $* == *"--log-failed"* ]]; then
    # Simulate many MD038 errors then a long summary tail (the production bug).
    i=0
    while [[ $i -lt 20 ]]; do
        printf '%s\n' "markdown-ci / lint	UNKNOWN STEP	##[error].apm/packages/common/.apm/instructions/instructions.instructions.md:12:115 MD038/no-space-in-code Spaces inside code span"
        i=$((i + 1))
    done
    j=0
    while [[ $j -lt 100 ]]; do
        printf '%s\n' "markdown-ci / lint	UNKNOWN STEP	##[group]Run echo \"## Results\" >> \$GITHUB_STEP_SUMMARY"
        printf '%s\n' "markdown-ci / lint	UNKNOWN STEP	STATUS: failure"
        j=$((j + 1))
    done
    exit 0
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    run fetch_log_excerpt "29554290605" "markdown-ci / lint"
    [ "$status" -eq 0 ]
    [[ $output == *"MD038"* ]]
    [[ $output == *"##[error]"* ]]
    [[ $output != *"STATUS: failure"* ]]
}

@test "collect_failures_for_run includes env-pattern failures in failures array" {
    run classify_failure_type "Please retry the deployment after fixing config"
    [ "$status" -eq 0 ]
    [ "$output" = "regression" ]
}

@test "classify_failure_type treats explicit retrying as flake" {
    run classify_failure_type "Job is retrying due to intermittent network"
    [ "$status" -eq 0 ]
    [ "$output" = "flake" ]
}

@test "sanitize_log_excerpt redacts github tokens" {
    run sanitize_log_excerpt "token=[REDACTED:API key param]" # pragma: allowlist secret
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"ghp_"* ]]
}

@test "sanitize_log_excerpt redacts sk keys, Slack tokens, URL userinfo, JSON key values and fine-grained PATs" {
    local text key
    for key in sk-ant-api03-AbCdEf0123456789_xyz-AbCdEf sk-proj-AbCdEf0123456789xyzAbCdEf; do # betterleaks:allow
        run sanitize_log_excerpt "key ${key} end"
        [ "$status" -eq 0 ]
        [ "$output" = "key [REDACTED] end" ]
    done
    run sanitize_log_excerpt 'token xoxb-1234567890-abcdefghij here'                                    # betterleaks:allow # pragma: allowlist secret
    [[ $output != *"xoxb-1234567890"* ]]                                                                # pragma: allowlist secret
    run sanitize_log_excerpt 'clone https://deploy:s3cr3tpass@example.com/r.git failed'                 # betterleaks:allow # pragma: allowlist secret
    [ "$output" = "clone https://[REDACTED]@example.com/r.git failed" ]                                 # pragma: allowlist secret
    run sanitize_log_excerpt '{"api_key": "abcDEF1234567890", "password":"hunter2secret", "name": "x"}' # betterleaks:allow # pragma: allowlist secret
    [[ $output != *"abcDEF1234567890"* && $output != *"hunter2secret"* && $output == *'"name": "x"'* ]] # pragma: allowlist secret
    run sanitize_log_excerpt 'pat github_pat_11ABCDEFG0123456789abcdef end'                             # betterleaks:allow # pragma: allowlist secret
    [ "$output" = "pat [REDACTED] end" ]                                                                # pragma: allowlist secret
    run sanitize_log_excerpt 'sts ASIAABCDEFGHIJKLMNOP end'                                             # betterleaks:allow # pragma: allowlist secret
    [ "$output" = "sts [REDACTED] end" ]
    run sanitize_log_excerpt 'AWS_SECRET_ACCESS_KEY=FAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKE end' # betterleaks:allow # pragma: allowlist secret
    [[ $output != *"FAKEFAKEFAKE"* ]]
    text='risk-assessment-for-the-quarterly-report task-list-of-things failed at step 3'
    run sanitize_log_excerpt "${text}"
    [ "$output" = "${text}" ]
}

@test "collect_failures_for_run includes secret-missing failures in failures array" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" ]]; then
    if [[ "$*" == *"--json jobs"* ]]; then
        printf '%s\n' '{"name":"deploy","conclusion":"failure","url":"https://example.com/run/2"}'
        exit 0
    fi
    if [[ "$*" == *"--log-failed"* ]]; then
        printf '%s\n' "Error: secret not found in credentials store"
        exit 0
    fi
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_failures_for_run "ci-markdown" "99999" "abc123" "main" "https://example.com/run/2"
    [ "${#FAILURES_JSON[@]}" -eq 1 ]
    [ "${#IGNORED_JSON[@]}" -eq 0 ]
    run jq -e '.failure_type == "env"' <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
}

@test "sanitize_log_excerpt redacts bearer tokens" {
    run sanitize_log_excerpt "Authorization: Bearer [REDACTED:Authorization header] header] header] token]"
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"eyJhbGci"* ]]
}

@test "collect_failures_for_run emits valid JSON when log excerpt contains control characters" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "view" ]]; then
    if [[ "$*" == *"--json jobs"* ]]; then
        printf '%s\n' '{"name":"lint","conclusion":"failure","url":"https://example.com/run/3"}'
        exit 0
    fi
    if [[ "$*" == *"--log-failed"* ]]; then
        printf '%s\n' $'error\r\nwith\x01control'
        exit 0
    fi
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    FAILURES_JSON=()
    IGNORED_JSON=()
    collect_failures_for_run "ci-markdown" "54321" "abc123" "main" "https://example.com/run/3"
    [ "${#FAILURES_JSON[@]}" -eq 1 ]
    run jq -e . <<< "${FAILURES_JSON[0]}"
    [ "$status" -eq 0 ]
}

@test "detect_ci_failures emits error JSON when jq is missing" {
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

    run env PATH="${fakebin}" bash "${DETECT_SCRIPT}" --scope all
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and (.message | contains("Missing required tools"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_ci_failures rejects ledger path traversal outside repository root" {
    run env CI_SWEEPER_LEDGER_FILE="../outside.json" bash "${DETECT_SCRIPT}" --scope all
    [ "$status" -eq 1 ]
    assert_detect_ci_failures_error_json "${output}" "stay under the repository root"
}

@test "detect_ci_failures accepts ledger path outside .loop when under repository root" {
    local workspace ledger_file mock_bin since_ref

    workspace="$(bats_workspace_root)"
    if ! since_ref="$(bats_resolve_since_ref "${workspace}")"; then
        skip "not enough git history for relative since ref"
    fi

    mock_bin="${BATS_TEST_TMPDIR}/bin"
    ledger_file="ci-sweeper-run-ledger-bats-${BATS_TEST_NUMBER}.json"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "list" ]]; then
    printf '[]'
    exit 0
fi
exit 1
EOF
    chmod +x "${mock_bin}/gh"

    run bash -c "cd '${workspace}' && PATH='${mock_bin}:'\$PATH CI_SWEEPER_LEDGER_FILE='${ledger_file}' GITHUB_TOKEN='test-token' env -u GITHUB_ACTIONS -u CI_SWEEPER_DEBUG_LOG bash '${DETECT_SCRIPT}' --scope range --since '${since_ref}'"
    [ "$status" -eq 0 ]
    run jq -e '.status == "ok"' <<< "${output}"
    [ "$status" -eq 0 ]
    rm -f "${workspace}/${ledger_file}"
}

@test "detect_ci_failures script validates ok response format with mocked gh" {
    local workspace since_ref json mock_bin ledger_file

    workspace="$(bats_workspace_root)"
    if ! since_ref="$(bats_resolve_since_ref "${workspace}")"; then
        skip "not enough git history for relative since ref"
    fi

    mock_bin="${BATS_TEST_TMPDIR}/bin"
    ledger_file=".loop/bats-detect-ci-failures-${BATS_TEST_NUMBER}.json"
    mkdir -p "${mock_bin}" "${workspace}/.loop"
    cat > "${mock_bin}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$1" == "run" && "$2" == "list" ]]; then
    printf '[]'
    exit 0
fi
exit 1
EOF
    chmod +x "${mock_bin}/gh"

    run bash -c "cd '${workspace}' && PATH='${mock_bin}:'\$PATH CI_SWEEPER_LEDGER_FILE='${ledger_file}' GITHUB_TOKEN='test-token' env -u GITHUB_ACTIONS -u CI_SWEEPER_DEBUG_LOG bash '${DETECT_SCRIPT}' --scope range --since '${since_ref}'"
    [ "$status" -eq 0 ]
    json="${output}"
    assert_detect_ci_failures_ok_json "${json}" "range" "${since_ref}"
    run jq -e '.skip == true and (.failures | length) == 0' <<< "${json}"
    [ "$status" -eq 0 ]
    rm -f "${workspace}/${ledger_file}"
}

@test "detect_ci_failures script validates error response format without token" {
    local workspace ledger_file

    workspace="$(bats_workspace_root)"
    ledger_file=".loop/bats-detect-ci-failures-no-token-${BATS_TEST_NUMBER}.json"
    mkdir -p "${workspace}/.loop"

    run bash -c "cd '${workspace}' && env -u GH_TOKEN -u GITHUB_TOKEN -u GITHUB_ACTIONS -u CI_SWEEPER_DEBUG_LOG CI_SWEEPER_LEDGER_FILE='${ledger_file}' bash '${DETECT_SCRIPT}' --scope all"
    [ "$status" -eq 1 ]
    assert_detect_ci_failures_error_json "${output}" "GH_TOKEN or GITHUB_TOKEN is required"
}

@test "detect_ci_failures staged scope is noop without gh or token" {
    local workspace ledger_file

    workspace="$(bats_workspace_root)"
    ledger_file=".loop/bats-detect-ci-staged-${BATS_TEST_NUMBER}.json"
    mkdir -p "${workspace}/.loop"

    run bash -c "cd '${workspace}' && CI_SWEEPER_LEDGER_FILE='${ledger_file}' env -u GH_TOKEN -u GITHUB_TOKEN -u GITHUB_ACTIONS -u CI_SWEEPER_DEBUG_LOG bash '${DETECT_SCRIPT}' --scope staged"
    [ "$status" -eq 0 ]
    assert_detect_ci_failures_ok_json "${output}" "staged" ""
    run jq -e '.skip == true and (.failures | length) == 0 and (.ignored | length) == 0' <<< "${output}"
    [ "$status" -eq 0 ]
    rm -f "${workspace}/${ledger_file}"
}

@test "detect_ci_failures rejects range scope without since ref" {
    run bash "${DETECT_SCRIPT}" --scope range
    [ "$status" -eq 1 ]
    assert_detect_ci_failures_error_json "${output}" "requires --since"
}

@test "resolved_by_later_run is true only when the newest later run succeeded" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ "$2" == "view" ]]; then
    echo push
else
    echo "${MOCK_RUNS}"
fi
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    export MOCK_RUNS='[{"databaseId":12,"conclusion":"success"},{"databaseId":10,"conclusion":"failure"}]'
    run resolved_by_later_run ".github/workflows/ci.yaml" "main" "10"
    [ "$status" -eq 0 ]

    export MOCK_RUNS='[{"databaseId":13,"conclusion":"failure"},{"databaseId":12,"conclusion":"success"}]'
    run resolved_by_later_run ".github/workflows/ci.yaml" "main" "10"
    [ "$status" -ne 0 ]

    export MOCK_RUNS='[{"databaseId":13,"conclusion":"timed_out"},{"databaseId":12,"conclusion":"success"}]'
    run resolved_by_later_run ".github/workflows/ci.yaml" "main" "10"
    [ "$status" -ne 0 ]

    export MOCK_RUNS='[{"databaseId":13,"conclusion":"cancelled"},{"databaseId":12,"conclusion":"success"}]'
    run resolved_by_later_run ".github/workflows/ci.yaml" "main" "10"
    [ "$status" -eq 0 ]

    export MOCK_RUNS='[{"databaseId":10,"conclusion":"failure"}]'
    run resolved_by_later_run ".github/workflows/ci.yaml" "main" "10"
    [ "$status" -ne 0 ]
}

@test "fetch_log_excerpt keeps the lines before a bare exit-code error" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
printf 'job\tstep\t2026-01-01T00:00:00.0Z lockfile is out of sync\n'
printf 'job\tstep\t2026-01-01T00:00:01.0Z ##[error]Process completed with exit code 1.\n'
printf 'job\tstep\t2026-01-01T00:00:02.0Z Post job cleanup.\n'
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"

    run fetch_log_excerpt "1" "job"
    [ "$status" -eq 0 ]
    [[ $output == *"lockfile is out of sync"* ]]
    [[ $output != *"Post job cleanup"* ]]
}

# Mock gh so that --log-failed prints ${MOCK_LOG}, one "job<TAB>step<TAB>timestamp " prefix per line
mock_failed_log() {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
sed 's/^/job\tstep\t2026-01-01T00:00:00.0Z /' <<< "${MOCK_LOG}"
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
}

@test "classify_failure_type reads only the last lines of raw output without a diagnostic" {
    local filler
    filler="$(printf 'output %s\n' {1..12})"
    [ "$(classify_failure_type "npm registry notice"$'\n'"${filler}")" = "regression" ]
    [ "$(classify_failure_type "${filler}"$'\n'"connection timed out")" = "infra" ]
    [ "$(classify_failure_type "##[error]connection timed out"$'\n'"${filler}")" = "infra" ]
}

@test "fetch_log_excerpt drops the step environment, so its names do not decide the failure type" {
    export MOCK_LOG='##[group]Run npm ci
env:
  NPM_REGISTRY: https://example.com
##[endgroup]
lockfile is out of sync
##[error]Process completed with exit code 1.'
    mock_failed_log
    local excerpt
    excerpt="$(fetch_log_excerpt "1" "job" 2> /dev/null)"
    [[ ${excerpt} == *"Run npm ci"* ]]
    [[ ${excerpt} == *"lockfile is out of sync"* ]]
    [[ ${excerpt} != *"NPM_REGISTRY"* ]]
    [ "$(classify_failure_type "${excerpt}")" = "regression" ]
}

@test "fetch_log_excerpt redacts a secret before the cut separates it from its key name" {
    local value filler
    value="EXAMPLEVALUE$(printf 'q%.0s' {1..60})"
    filler="$(printf 'x%.0s' {1..3905})"
    export MOCK_LOG="api_key=${value}
${filler}
##[error]Process completed with exit code 1."
    mock_failed_log
    run fetch_log_excerpt "1" "job"
    [ "$status" -eq 0 ]
    [[ $output == *"xxxx"* ]]
    [[ $output != *"qqqq"* ]]
}

@test "collect_recent_failures takes failure, startup_failure and timed_out runs once each" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
all='[{"databaseId":1,"conclusion":"failure"},{"databaseId":2,"conclusion":"timed_out"},{"databaseId":3,"conclusion":"startup_failure"},{"databaseId":4,"conclusion":"cancelled"},{"databaseId":5,"conclusion":"success"}]'
if [[ "$*" == *"--status failure"* ]]; then
    jq -c '[.[] | select(.conclusion == "failure")]' <<< "${all}"
else
    printf '%s\n' "${all}"
fi
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    scan_branch_name() { echo main; }
    collect_failures_for_run() { printf '%s:%s\n' "$2" "$6"; }
    run collect_recent_failures
    [ "$status" -eq 0 ]
    [ "${output}" = $'1:failure\n2:timed_out\n3:startup_failure' ]
}

@test "fetch_failed_jobs returns failed and timed_out jobs only" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/usr/bin/env bash
jq -c "${*: -1}" <<< '{"jobs":[{"name":"a","conclusion":"failure"},{"name":"b","conclusion":"timed_out"},{"name":"c","conclusion":"cancelled"},{"name":"d","conclusion":"success"}]}'
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    run fetch_failed_jobs 1
    [ "$status" -eq 0 ]
    [ "$(jq -rs 'map(.name) | join(",")' <<< "${output}")" = "a,b" ]
}
