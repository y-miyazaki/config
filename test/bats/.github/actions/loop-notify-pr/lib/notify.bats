#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-notify-pr/lib/notify.sh

# Use cases:
# - build_comment_body includes agent overview and summary from notify json
# - build_comment_body includes agent appendix when present
# - build_comment_body includes fix context from notify json
# - build_comment_body includes marker and outcome
# - build_comment_body includes L2 next step when bot fix PR created
# - build_comment_body includes L3 auto-merge note when enabled
# - build_comment_body L3 next step depends only on PR_AUTO_MERGE
# - build_comment_body next step appears for pr_created and legacy pr-created only
# - build_comment_body renders agent_loop_max_attempts in the attempt row
# - build_comment_body shows Reason row for reject reason
# - build_comment_body shows Reason even when changed files exist
# - build_comment_body redacts secrets in reject reason
# - build_comment_body uses watch message when outcome is watch
# - build_comment_body ends with the shared Meta block and Loop Engineering footer, no Created By line
# - resolve_actor uses login when gh api user succeeds
# - resolve_actor falls back when gh api user fails with error JSON on stdout
# - redact_sensitive_text redacts bearer tokens
# - text_truncate truncates to max
# - truncate_text_at_boundary keeps every line before the cut intact
# - truncate_text_at_boundary returns short text unchanged
# - truncate_text_at_boundary cuts at the last sentence end before max
# - truncate_text_at_boundary cuts at a word boundary when no sentence end fits
# - truncate_text_at_boundary honors Japanese sentence endings
# - check_required_inputs fails when LOOP_NAME is empty
# - check_required_inputs passes when required fields are set
# - build_comment_body leaves out the Bot fix PR and Failed run rows when they have no value
# - an entity target (Issue or PR that started the run) gets the same comment, only when nothing was delivered, on Issue or PR alike
# - a delivered run on an entity target updates an earlier marker comment and never creates one; no trigger reply is posted there
# - find_existing_comment returns only a comment this token wrote that starts with the marker

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-notify-pr/lib/notify.sh"
    GITHUB_OUTPUT="$(mktemp)"
    GITHUB_SERVER_URL="https://github.com"
    LOOP_NAME="ci-sweeper"
    LOOP_RUN_ID="99"
    OUTCOME="pr_created"
    PR_NUMBER="42"
    REPOSITORY="owner/repo"
    GITHUB_TOKEN="test-token"
    ATTEMPTS="1"
    AGENT_LOOP_MAX_ATTEMPTS="3"
    COMMIT_SHA="abcdefghijk"
    VERDICT="APPROVE"
    REJECT_REASON=""
    PR_AUTO_MERGE="false"
    FIX_PR_NUMBER="406"
    FIX_PR_URL="https://github.com/owner/repo/pull/406"
    TARGET_JSON='{"to":{"branch":"feature/x","pr_number":42},"workflow_name":"ci-test","workflow_run_id":"123"}'
    NOTIFY_CONTEXT_JSON='{"changed_files":["docs/a.md"],"diff_stat":" 1 file changed, 2 insertions(+)","fix_summary":"Address CI failure in lint (ci-test)","agent_summary":"","baseline_ref":"abc"}'
}

teardown() {
    rm -f "${GITHUB_OUTPUT:-}"
}

@test "build_comment_body ends with the shared Meta block and Loop Engineering footer, no Created By line" {
    AGENT_ENGINE="cursor"
    USAGE_JSON='{"total_input_tokens":100000,"total_output_tokens":6000,"model":"Composer-2.5"}'
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"<summary>Meta</summary>"* ]]
    [[ $output == *"| engine | cursor |"* ]]
    [[ $output == *"</details>"$'\n\n'"${LOOP_META_FOOTER}" ]]
    [[ $output != *"Created By"* ]]
}

@test "build_comment_body includes agent overview and summary from notify json" {
    NOTIFY_CONTEXT_JSON='{"changed_files":["docs/a.md"],"diff_stat":" 1 file changed","fix_summary":"Address CI failure in lint (ci-test)","agent_report_overview":"CI failed on MD001; fixed heading in docs/foo.md.","agent_report_summary":"### Fixes Applied\n\n| Workflow / Job | Root cause | Fix |\n| --- | --- | --- |\n| ci / lint | MD001 | heading fix |","agent_summary":"","baseline_ref":"abc"}'
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"### Overview"* ]]
    [[ $output == *"MD001"* ]]
    [[ $output == *"### Summary"* ]]
    [[ $output == *"### Fixes Applied"* ]]
    [[ $output == *"### Changes"* ]]
    [[ $output == *"docs/a.md"* ]]
    [[ $output != *"### Fix context"* ]]
    [[ $output != *"Address CI failure in lint"* ]]
}

@test "build_comment_body includes agent appendix when present" {
    NOTIFY_CONTEXT_JSON='{"changed_files":[],"diff_stat":"","fix_summary":"Address CI failure in lint (ci)","agent_summary":"Patched the flake.","baseline_ref":"abc"}'
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"### Agent summary (appendix)"* ]]
    [[ $output == *"Patched the flake."* ]]
}

@test "build_comment_body includes fix context from notify json" {
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"Address CI failure in lint (ci-test)"* ]]
    [[ $output == *"docs/a.md"* ]]
    [[ $output == *"1 file changed"* ]]
}

@test "build_comment_body includes marker and outcome" {
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"<!-- loop-notify-pr:v1:ci-sweeper -->"* ]]
    [[ $output == *"## Loop notification: ci-sweeper"* ]]
    [[ $output != *"| Outcome |"* ]]
    [[ $output != *"| Loop run |"* ]]
    [[ $output != *"| Timestamp |"* ]]
    [[ $output == *"| outcome | pr_created |"* ]]
    [[ $output == *"| Bot fix PR | [#406]"* ]]
    [[ $output == *"| actor | \`loop-bot\` |"* ]]
    [[ $output == *"| branch | [feature/x](https://github.com/owner/repo/tree/feature/x) |"* ]]
    [[ $output != *"| Actor |"* ]]
    [[ $output != *"| Branch |"* ]]
    [[ $output == *"abcdefghijk"* ]]
    [[ $output == *"https://github.com/owner/repo/commit/abcdefghijk"* ]]
    [[ $output == *"actions/runs/99"* ]]
}

@test "build_comment_body includes L2 next step when bot fix PR created" {
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"Next step (L2)"* ]]
    [[ $output == *"Merge or close the bot fix PR"* ]]
}

@test "build_comment_body includes L3 auto-merge note when enabled" {
    PR_AUTO_MERGE="true"
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"Next step (L3)"* ]]
    [[ $output == *"auto-merge"* ]]
}

@test "build_comment_body L3 next step depends only on PR_AUTO_MERGE" {
    PR_AUTO_MERGE="true"
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"**Next step (L3):** Bot fix PR will auto-merge when checks pass."* ]]
    [[ $output != *"Next step (L2)"* ]]
    PR_AUTO_MERGE="false"
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"**Next step (L2):** Merge or close the bot fix PR"* ]]
    [[ $output != *"Next step (L3)"* ]]
}

@test "build_comment_body next step appears for pr_created and legacy pr-created only" {
    local outcome
    for outcome in "pr_created" "pr-created"; do
        OUTCOME="${outcome}"
        run build_comment_body "loop-bot"
        [ "$status" -eq 0 ]
        [[ $output == *"Next step (L2)"* ]]
    done
    for outcome in "pr_pushed" "unchanged"; do
        OUTCOME="${outcome}"
        run build_comment_body "loop-bot"
        [ "$status" -eq 0 ]
        [[ $output != *"Next step"* ]]
    done
}

@test "build_comment_body redacts secrets in reject reason" {
    OUTCOME="rejected"
    NOTIFY_CONTEXT_JSON='{"changed_files":[],"diff_stat":"","fix_summary":"","agent_summary":"","baseline_ref":""}'
    REJECT_REASON="failed with Bearer super-secret-token-value"
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"| Reason |"* ]]
    [[ $output == *"Bearer [REDACTED]"* ]]
    [[ $output != *"super-secret-token-value"* ]]
}

@test "build_comment_body renders agent_loop_max_attempts in the attempt row" {
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"| attempt | 1/3 |"* ]]
    [[ $output != *"| Attempt |"* ]]
}

@test "build_comment_body shows Reason even when changed files exist" {
    OUTCOME="rejected"
    VERDICT="REJECT"
    FIX_PR_NUMBER=""
    FIX_PR_URL=""
    REJECT_REASON="Diff addresses coverage threshold; deferred by checker criteria"
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"| Reason | Diff addresses coverage threshold; deferred by checker criteria |"* ]]
    [[ $output == *"### Fix context"* ]]
    [[ $output == *"Address CI failure in lint (ci-test)"* ]]
}

@test "build_comment_body shows Reason row for reject reason" {
    OUTCOME="rejected"
    VERDICT="REJECT"
    FIX_PR_NUMBER=""
    FIX_PR_URL=""
    NOTIFY_CONTEXT_JSON='{"changed_files":[],"diff_stat":"","fix_summary":"","agent_summary":"","baseline_ref":""}'
    REJECT_REASON="No file changes produced"
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output != *"| Verdict |"* ]]
    [[ $output == *"| verdict | REJECT |"* ]]
    [[ $output == *"| Reason | No file changes produced |"* ]]
    [[ $output != *"### Fix context"* ]]
}

@test "build_comment_body uses watch message when outcome is watch" {
    OUTCOME="watch"
    NOTIFY_CONTEXT_JSON='{"changed_files":[],"diff_stat":"","fix_summary":"","agent_summary":"","baseline_ref":""}'
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"classified as **watch**"* ]]
}

@test "redact_sensitive_text redacts bearer tokens" {
    run redact_sensitive_text "Authorization: Bearer abc.def.ghi"
    [ "$status" -eq 0 ]
    [[ $output == *"Authorization: [REDACTED]"* ]] || [[ $output == *"Bearer [REDACTED]"* ]]
}

@test "resolve_actor falls back when gh api user fails with error JSON on stdout" {
    local mock_bin
    mock_bin="$(mktemp -d)"
    cat > "${mock_bin}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ $1 == api && $2 == user ]]; then
    printf '%s' '{"message":"Resource not accessible by integration","documentation_url":"https://docs.github.com/rest/users/users#get-the-authenticated-user","status":"403"}'
    exit 1
fi
exit 1
EOF
    chmod +x "${mock_bin}/gh"
    PATH="${mock_bin}:${PATH}"
    run resolve_actor
    rm -rf "${mock_bin}"
    [ "$status" -eq 0 ]
    [ "$output" = "github-actions" ]
    [[ $output != *"Resource not accessible"* ]]
}

@test "resolve_actor uses login when gh api user succeeds" {
    local mock_bin
    mock_bin="$(mktemp -d)"
    cat > "${mock_bin}/gh" << 'EOF'
#!/usr/bin/env bash
if [[ $1 == api && $2 == user ]]; then
    echo "loop-bot[bot]"
    exit 0
fi
exit 1
EOF
    chmod +x "${mock_bin}/gh"
    PATH="${mock_bin}:${PATH}"
    run resolve_actor
    rm -rf "${mock_bin}"
    [ "$status" -eq 0 ]
    [ "$output" = "loop-bot[bot]" ]
}

@test "text_truncate truncates to max" {
    run text_truncate "abcdefghij" 5
    [ "$status" -eq 0 ]
    [ "$output" = "abcde" ]
}

@test "truncate_text_at_boundary returns short text unchanged" {
    run truncate_text_at_boundary "Short enough." 100
    [ "$status" -eq 0 ]
    [ "$output" = "Short enough." ]
}

@test "truncate_text_at_boundary cuts at the last sentence end before max" {
    run truncate_text_at_boundary "First sentence. Second sentence. Third runs past the limit here." 35
    [ "$status" -eq 0 ]
    [ "$output" = "First sentence. Second sentence. …" ]
}

@test "truncate_text_at_boundary cuts at a word boundary when no sentence end fits" {
    run truncate_text_at_boundary "alpha beta gamma delta epsilon zeta" 20
    [ "$status" -eq 0 ]
    [[ $output == *"…" ]]
    [[ $output != *"delt…" ]]
}

@test "truncate_text_at_boundary keeps every line before the cut intact" {
    run truncate_text_at_boundary $'- Updated lib/foo.sh for the case\n- Second item ends here.\n- Third item runs past the limit' 70
    [ "$status" -eq 0 ]
    [ "$output" = $'- Updated lib/foo.sh for the case\n- Second item ends here. …' ]
}

@test "truncate_text_at_boundary honors Japanese sentence endings" {
    run truncate_text_at_boundary "最初の文です。次の文はとても長くて上限を超えてしまいます。" 10
    [ "$status" -eq 0 ]
    [ "$output" = "最初の文です。 …" ]
}

# run_main_with_gh runs main with a gh stub that records its calls; $1 = id of an existing marker comment (may be empty).
run_main_with_gh() {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    export GH_CALLS="${BATS_TEST_TMPDIR}/calls" EXISTING_ID="$1"
    : > "${GH_CALLS}"
    cat > "${BATS_TEST_TMPDIR}/bin/gh" << 'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "${GH_CALLS}"
case "$1 $2" in
    "issue view" | "pr view") [[ -z ${EXISTING_ID} ]] || printf '%s\n' "${EXISTING_ID}" ;;
    "api graphql") cat > /dev/null; printf 'https://example.test/c\n' ;;
    "api user") printf 'loop-bot\n' ;;
esac
exit 0
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
    PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
    run main
    [ "$status" -eq 0 ]
}

@test "build_comment_body leaves out rows without a value and tells how to retry on an entity target" {
    TARGET_JSON='{"key":"issue:7","entity":{"kind":"issue","number":7},"to":{"branch":"main"}}'
    FIX_PR_NUMBER=""
    FIX_PR_URL=""
    NOTIFY_CONTEXT_JSON="{}"
    OUTCOME="error"
    REJECT_REASON="push failed"
    run build_comment_body "loop-bot"
    [ "$status" -eq 0 ]
    [[ $output == *"| Reason | push failed |"* ]]
    [[ $output == *"This run delivered nothing."* ]]
    [[ $output != *"Bot fix PR"* ]]
    [[ $output != *"Failed run"* ]]
    [[ $output == *"| outcome | error |"* ]]
}

@test "main posts on the Issue of an entity target when nothing was delivered, without a trigger reply" {
    TARGET_JSON='{"entity":{"kind":"issue","number":7},"to":{"branch":"main"}}'
    PR_NUMBER=7
    TRIGGER_COMMENT_ID=55
    local outcome
    for outcome in rejected error unchanged watch; do
        OUTCOME="${outcome}"
        run_main_with_gh ""
        grep -q '^issue comment 7 ' "${GH_CALLS}"
        [ "$(grep -c '^pr \|comments/55\|issues/7/comments' "${GH_CALLS}")" -eq 0 ]
    done
}

@test "main posts on the PR of an entity target when nothing was delivered" {
    TARGET_JSON='{"entity":{"kind":"pr","number":9},"to":{"branch":"main"}}'
    PR_NUMBER=9
    OUTCOME="unchanged"
    run_main_with_gh ""
    grep -q '^pr comment 9 ' "${GH_CALLS}"
}

@test "main stays silent on an entity target after a delivery and only updates an earlier comment" {
    TARGET_JSON='{"entity":{"kind":"issue","number":7},"to":{"branch":"main"}}'
    PR_NUMBER=7
    OUTCOME="pr_created"
    run_main_with_gh ""
    [ "$(grep -c ' comment \|graphql' "${GH_CALLS}")" -eq 0 ]
    run_main_with_gh "node-1"
    grep -q '^api graphql ' "${GH_CALLS}"
    [ "$(grep -c ' comment ' "${GH_CALLS}")" -eq 0 ]
}

@test "main posts on a PR target for a delivered outcome too" {
    OUTCOME="pr_pushed"
    run_main_with_gh ""
    grep -q '^pr comment 42 ' "${GH_CALLS}"
}

@test "check_required_inputs fails when LOOP_NAME is empty" {
    LOOP_NAME=""
    run check_required_inputs
    [ "$status" -ne 0 ]
}

@test "check_required_inputs passes when required fields are set" {
    run check_required_inputs
    [ "$status" -eq 0 ]
}

@test "find_existing_comment returns only an own comment that starts with the marker" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    # Runs the --jq filter on a fixed comment list, like gh does
    cat > "${BATS_TEST_TMPDIR}/bin/gh" << 'EOF'
#!/bin/bash
while [[ $# -gt 0 && $1 != --jq ]]; do shift; done
jq -r "$2" << 'JSON'
{"comments":[
  {"id":"other","url":"u-other","viewerDidAuthor":false,"body":"<!-- m --> fake"},
  {"id":"quote","url":"u-quote","viewerDidAuthor":true,"body":"> <!-- m --> quoted"},
  {"id":"own","url":"u-own","viewerDidAuthor":true,"body":"<!-- m --> report"}
]}
JSON
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
    PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"

    run find_existing_comment "<!-- m -->"
    [ "$output" = "own" ]
    run find_existing_comment "<!-- m -->" url
    [ "$output" = "u-own" ]
}
