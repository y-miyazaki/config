#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/github/.apm/skills/github-pr-review/scripts/detect_pr_review.sh
#
# Use cases:
# - emits handoff_key, report_path, SHAs, and changed_files for a human PR
# - emits result.entity.kind pr for the loop entity platform
# - never skips on policy: a bot author, a draft, labels and a fork head are reported as result.gate facts for the caller's admission step
# - reports the head origin as result.gate.pr_scope.isCrossRepository (true, false, or null when unknown) and the PR title as pr_scope.title (event or gh)
# - reports result.gate.pr_scope (isDraft, labels, author.login, author.is_bot) in gh shape
# - reports result.gate.dedupe.reviewed when a Bot-authored marker review exists; PR_FORCE gathers no reviews and reports no fact
# - ignores a marker in a review not authored by a Bot (forgery guard)
# - hydrates PR facts from pull_request_target and workflow_dispatch events
# - errors on a missing or invalid PR number
# - fails closed when required facts cannot be fetched (no gh, gh failure)
# - hydrates workflow_dispatch facts, reviews, and paginated changed files via a stub gh
# - treats an event with a missing repository name as a fork head
# - reports the PR state (open, closed, merged) in result.gate.entity only when it is known

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DETECT_SCRIPT="$(apm_skill_script_path github-pr-review detect_pr_review.sh)"
MARKER='<!-- github-pr-review:v1 -->'

# run_detect: Run detect with a clean env plus caller-supplied assignments
run_detect() {
    run env -i PATH="${PATH}" HOME="${HOME}" PR_CHANGED_FILES_JSON='["a.sh"]' "$@" bash "${DETECT_SCRIPT}"
}

# stub_gh: Create a stub gh on PATH_STUB; behavior driven by env
#   GH_PR_VIEW_JSON  stdout for `gh pr view`
#   GH_FILES_OUT     stdout for `gh api .../files` (one filename per line, pages concatenated)
#   GH_REVIEWS_OUT   stdout for `gh api .../reviews`
#   GH_FAIL          when set, every call logs and exits 1
stub_gh() {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    cat > "${BATS_TEST_TMPDIR}/bin/gh" << 'STUB'
#!/bin/bash
echo "$*" >> "${GH_LOG:-/dev/null}"
if [[ -n ${GH_FAIL:-} ]]; then exit 1; fi
if [[ $1 == "pr" && $2 == "view" ]]; then printf '%s' "${GH_PR_VIEW_JSON:-}"; exit 0; fi
if [[ $1 == "api" ]]; then
    case "$*" in
        */files*) printf '%s' "${GH_FILES_OUT:-}" ;;
        */reviews*) printf '%s' "${GH_REVIEWS_OUT:-[]}" ;;
    esac
    exit 0
fi
exit 1
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
}

# run_dispatch: workflow_dispatch run with stub gh and token env; extra args are env assignments
run_dispatch() {
    local event="${BATS_TEST_TMPDIR}/dispatch.json"
    printf '%s' '{"inputs":{"pr_number":"5"}}' > "${event}"
    stub_gh
    run env -i PATH="${BATS_TEST_TMPDIR}/bin:${PATH}" HOME="${HOME}" GH_TOKEN=x GITHUB_REPOSITORY=o/r \
        GITHUB_EVENT_PATH="${event}" GH_LOG="${BATS_TEST_TMPDIR}/gh.log" "$@" bash "${DETECT_SCRIPT}"
}

PR_VIEW_OK='{"author":{"is_bot":false},"isDraft":false,"isCrossRepository":false,"labels":[],"baseRefOid":"bb","headRefOid":"hh"}'

@test "dispatch hydration emits facts, marker-free reviews, and paginated files" {
    run_dispatch GH_PR_VIEW_JSON="${PR_VIEW_OK}" GH_REVIEWS_OUT='[{"body":"x"}]' GH_FILES_OUT=$'a.sh\nb.sh\nc.sh\n'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.base_sha == "bb" and .result.head_sha == "hh"
        and .result.changed_files == ["a.sh","b.sh","c.sh"] and .result.event_name == "workflow_dispatch"' <<< "${output}"
    [ "$status" -eq 0 ]
    run grep -c -- '--paginate' "${BATS_TEST_TMPDIR}/gh.log"
    [ "$output" -ge 2 ]
}

@test "dispatch hydration reports a bot author and a draft PR as gate facts instead of skipping" {
    run_dispatch GH_PR_VIEW_JSON='{"author":{"login":"renovate[bot]","is_bot":true},"isDraft":true,"isCrossRepository":false,"labels":[],"baseRefOid":"bb","headRefOid":"hh"}' \
        GH_REVIEWS_OUT='[]' GH_FILES_OUT=$'a.sh\n'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.pr_scope.author == {login:"renovate[bot]",is_bot:true} and .result.gate.pr_scope.isDraft == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "dispatch hydration reports a fork PR head as a gate fact" {
    run_dispatch GH_PR_VIEW_JSON='{"author":{"is_bot":false},"isDraft":false,"isCrossRepository":true,"labels":[],"baseRefOid":"bb","headRefOid":"hh"}'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.pr_scope.isCrossRepository == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "dispatch hydration reports labels as a gate fact" {
    run_dispatch GH_PR_VIEW_JSON='{"author":{"is_bot":false},"isDraft":false,"isCrossRepository":false,"labels":[{"name":"no-loop"}],"baseRefOid":"bb","headRefOid":"hh"}' \
        GH_FILES_OUT=$'a.sh\n'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.pr_scope.labels == [{name:"no-loop"}]' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "dispatch hydration reports a marker review as the dedupe.reviewed fact" {
    run_dispatch GH_PR_VIEW_JSON="${PR_VIEW_OK}" GH_FILES_OUT=$'a.sh\n' \
        GH_REVIEWS_OUT="[{\"body\":\"${MARKER}\",\"user\":{\"type\":\"Bot\"}}]"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.dedupe == {reviewed:true}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports reviewed false when the reviews lack the marker" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[{"body":"lgtm"},{"body":null}]'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.dedupe == {reviewed:false}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "emits handoff_key and report_path for a human PR" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]' PR_BASE_SHA=b1 PR_HEAD_SHA=h1 GITHUB_EVENT_NAME=pull_request_target
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.handoff_key == "entity:pr:77" and .result.report_path == ".loop-review/pr-77.json"
        and .result.base_sha == "b1" and .result.head_sha == "h1" and .result.changed_files == ["a.sh"]
        and .result.event_name == "pull_request_target" and .result.force == false
        and .verifier_context == "PR #77 base b1 head h1 files: 1"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "emits result.entity.kind pr for a human PR" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]' PR_BASE_SHA=b1 PR_HEAD_SHA=h1
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.entity == {"kind": "pr"}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports the PR state as the gate entity fact and omits it when unknown" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]' PR_BASE_SHA=b1 PR_HEAD_SHA=h1 PR_IS_FORK=false
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.entity == {kind:"pr",number:77}' <<< "${output}"
    [ "$status" -eq 0 ]

    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]' PR_BASE_SHA=b1 PR_HEAD_SHA=h1 PR_IS_FORK=false PR_STATE=closed
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.entity == {kind:"pr",number:77,state:"closed"}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "derives merged from the pull_request event" {
    local event="${BATS_TEST_TMPDIR}/event.json"
    printf '%s' '{"action":"closed","number":77,"pull_request":{"number":77,"state":"closed","merged":true,"draft":false,"user":{"type":"User"},"head":{"sha":"h1","repo":{"full_name":"o/r"}},"base":{"sha":"b1"},"labels":[]},"repository":{"full_name":"o/r"}}' > "${event}"
    run_detect GITHUB_EVENT_PATH="${event}" GITHUB_EVENT_NAME=pull_request_target PR_REVIEWS_JSON='[]'
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.entity.state == "merged"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "errors on a non-numeric PR number" {
    run_detect PR_NUMBER=abc
    [ "$status" -ne 0 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "errors when changed files cannot be fetched and are not seeded" {
    run env -i PATH="${PATH}" HOME="${HOME}" PR_NUMBER=77 PR_REVIEWS_JSON='[]' bash "${DETECT_SCRIPT}"
    [ "$status" -ne 0 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "errors when gh fails during dispatch hydration" {
    run_dispatch GH_FAIL=1
    [ "$status" -ne 0 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "errors when gh is unavailable and PR facts are not seeded" {
    local event="${BATS_TEST_TMPDIR}/dispatch.json"
    printf '%s' '{"inputs":{"pr_number":"5"}}' > "${event}"
    run_detect GITHUB_EVENT_PATH="${event}" PR_REVIEWS_JSON='[]'
    [ "$status" -ne 0 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "errors when reviews cannot be fetched and are not seeded" {
    run_detect PR_NUMBER=77
    [ "$status" -ne 0 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "errors without a PR number" {
    run_detect
    [ "$status" -ne 0 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "force gathers no reviews and reports no dedupe fact" {
    run_detect PR_NUMBER=77 PR_FORCE=true PR_REVIEWS_JSON="[{\"body\":\"${MARKER}\\nfindings\",\"user\":{\"type\":\"Bot\"}}]"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.force == true and (.result.gate | has("dedupe") | not)' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "hydrates from pull_request_target event" {
    local event="${BATS_TEST_TMPDIR}/event.json"
    cat > "${event}" << 'JSON'
{"action":"opened","repository":{"full_name":"o/r"},
 "pull_request":{"number":9,"user":{"type":"User"},"draft":false,
  "head":{"sha":"hh","repo":{"full_name":"o/r"}},"base":{"sha":"bb"},
  "labels":[{"name":"x"}]}}
JSON
    run_detect GITHUB_EVENT_PATH="${event}" GITHUB_EVENT_NAME=pull_request_target PR_REVIEWS_JSON='[]'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.pr_number == 9 and .result.base_sha == "bb" and .result.head_sha == "hh"
        and .result.event_action == "opened" and .result.event_name == "pull_request_target"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "hydrates from workflow_dispatch event" {
    local event="${BATS_TEST_TMPDIR}/event.json"
    printf '%s' '{"inputs":{"pr_number":"77","force":"true"}}' > "${event}"
    run_detect GITHUB_EVENT_PATH="${event}" PR_REVIEWS_JSON='[]' PR_AUTHOR_TYPE=User PR_DRAFT=false PR_IS_FORK=false \
        PR_TITLE=t PR_LABELS_JSON='[]' PR_BASE_SHA=bb PR_HEAD_SHA=hh
    [ "$status" -eq 0 ]
    run jq -e '.result.pr_number == 77 and .result.force == true and .result.event_name == "workflow_dispatch"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "ignores a marker review not authored by a bot" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON="[{\"body\":\"${MARKER}\\nforged\",\"user\":{\"type\":\"User\"}},{\"body\":\"${MARKER}\"}]"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.dedupe == {reviewed:false}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports the bot author, draft and labels as gate facts and never skips" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]' PR_AUTHOR_TYPE=Bot PR_AUTHOR_LOGIN=app/x PR_DRAFT=true PR_LABELS_JSON='["loop-automation","bug"]'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.pr_scope == {isCrossRepository:null,isDraft:true,title:"",labels:[{name:"loop-automation"},{name:"bug"}],author:{login:"app/x",is_bot:true}}' <<< "${output}"
    [ "$status" -eq 0 ]
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]'
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.pr_scope == {isCrossRepository:null,isDraft:false,title:"",labels:[],author:{login:"",is_bot:false}}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports a fork PR head as a gate fact instead of skipping, and an unknown origin as null" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]' PR_IS_FORK=true
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.pr_scope.isCrossRepository == true' <<< "${output}"
    [ "$status" -eq 0 ]
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON='[]'
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.pr_scope | has("isCrossRepository") and .isCrossRepository == null' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports the PR title as a gate fact from the event and from gh on dispatch" {
    local event="${BATS_TEST_TMPDIR}/event.json"
    cat > "${event}" << 'JSON'
{"action":"opened","repository":{"full_name":"o/r"},
 "pull_request":{"number":9,"title":"WIP: parser","user":{"type":"User"},"draft":false,
  "head":{"sha":"hh","repo":{"full_name":"o/r"}},"base":{"sha":"bb"},"labels":[]}}
JSON
    run_detect GITHUB_EVENT_PATH="${event}" GITHUB_EVENT_NAME=pull_request_target PR_REVIEWS_JSON='[]'
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.pr_scope.title == "WIP: parser" and .result.gate.pr_scope.isCrossRepository == false' <<< "${output}"
    [ "$status" -eq 0 ]
    run_dispatch GH_PR_VIEW_JSON='{"author":{"is_bot":false},"isDraft":false,"isCrossRepository":false,"labels":[],"baseRefOid":"bb","headRefOid":"hh","title":"[wip] cache"}' \
        GH_FILES_OUT=$'a.sh\n'
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.pr_scope.title == "[wip] cache"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports a fork head from a pull_request_target event" {
    local event="${BATS_TEST_TMPDIR}/event.json"
    cat > "${event}" << 'JSON'
{"action":"opened","repository":{"full_name":"o/r"},
 "pull_request":{"number":9,"user":{"type":"User"},"draft":false,
  "head":{"sha":"hh","repo":{"full_name":"fork/r"}},"base":{"sha":"bb"},"labels":[]}}
JSON
    run_detect GITHUB_EVENT_PATH="${event}" GITHUB_EVENT_NAME=pull_request_target PR_REVIEWS_JSON='[]'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.pr_scope.isCrossRepository == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports a Bot-authored marker review as dedupe.reviewed" {
    run_detect PR_NUMBER=77 PR_REVIEWS_JSON="[{\"body\":\"${MARKER}\\nfindings\",\"user\":{\"type\":\"Bot\"}}]"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.dedupe == {reviewed:true}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "treats an event with a missing repository name as a fork head" {
    local event="${BATS_TEST_TMPDIR}/event.json"
    cat > "${event}" << 'JSON'
{"action":"opened",
 "pull_request":{"number":9,"user":{"type":"User"},"draft":false,
  "head":{"sha":"hh"},"base":{"sha":"bb"},"labels":[]}}
JSON
    run_detect GITHUB_EVENT_PATH="${event}" GITHUB_EVENT_NAME=pull_request_target PR_REVIEWS_JSON='[]'
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.pr_scope.isCrossRepository == true' <<< "${output}"
    [ "$status" -eq 0 ]
}
