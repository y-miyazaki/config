#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-detect/lib/internal/admission.sh

# Use cases:
# - admission_circuit_breaker_open trips at three consecutive failures
# - admission_circuit_breaker_open closes after 30 days and stays open without a valid last_run
# - admission_read_budget_limits prefers budget file over defaults
# - admission_budget_exceeded trips when the budget file is not a valid budget object (fail closed)
# - admission_budget_exceeded trips when daily run count reaches max
# - admission_budget_exceeded allows runs under the daily cap
# - admission_budget_exceeded trips when daily token count reaches max
# - admission_budget_exceeded fails closed under a cost cap when usage or cost is unreadable
# - admission_budget_exceeded counts legacy pattern and tokens_estimate log entries
# - admission_budget_exceeded applies a token-only limit when no run limit is configured
# - admission_budget_exceeded excludes skipped entries from run and token aggregation
# - admission_budget_exceeded still counts entries that carry target_key
# - admission_actor_is_bot is the one bot definition (type Bot, login bot, suffix -bot or [bot], app/ prefix; humans such as abbot are not bots)
# - admission_actor_trusted accepts MEMBER, OWNER and COLLABORATOR, or the repository owner, on every repository and refuses the rest
# - admission_evaluate admits a result without a gate, fails closed on an unknown entity state and skips the check when no state is reported
# - admission_evaluate_delivery refuses pr_push without a PR number and admits everything else
# - admission_evaluate_head admits a same-repository head only: a fork is head_untrusted and an unknown fact is fact_missing
# - admission_evaluate_pr_scope refuses a fork or unknown head first, then a draft, a wip title, a labelled PR and a non-allowlisted bot author by token, ignores unknown tokens (fork included) and lets an explicit PR number bypass the bot rule
# - admission_evaluate applies the PR scope rule to a reported pr_scope fact (denylist passed in) after the entity state check and before the actor checks, refuses a pr entity without pr_scope (fact_missing), and skips the PR scope entirely when the caller already decided it
# - admission_evaluate trusts a repository owner without a trusted association
# - admission_evaluate refuses an entity a review of this loop already covers (dedupe.reviewed) with already_reviewed, and treats an absent or false fact as not reviewed
# - admission_evaluate_target decides the circuit breaker first, then a pending PR that is OPEN or unresolved
# - admission_evaluate and admission_evaluate_target share one circuit breaker verdict
# - admission_circuit_breaker_verdict refuses a failure counter that is not a count (fact_missing) and admits a missing one
# - admission_evaluate refuses a closed or merged entity, an untrusted or bot actor, a missing mention, an open PR, an open circuit breaker and a domain skip, in that order
# - admission_evaluate applies the bot check to every source but schedule, the association check to webhooks (required) and to other sources (when reported), and the mention check to webhooks only

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-detect/lib/internal/_init.sh"
    GUARDS_TMP="$(mktemp -d)"
    export GUARDS_TMP
}

teardown() {
    rm -rf "${GUARDS_TMP}"
}

@test "admission_circuit_breaker_open trips at three consecutive failures" {
    run admission_circuit_breaker_open 2
    [ "$status" -ne 0 ]

    run admission_circuit_breaker_open 3
    [ "$status" -eq 0 ]

    run admission_circuit_breaker_open 5
    [ "$status" -eq 0 ]
}

@test "admission_circuit_breaker_open closes after 30 days and stays open without a valid last_run" {
    local today old recent
    today="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    recent="$(date -u -d '29 days ago' +%Y-%m-%dT%H:%M:%SZ 2> /dev/null || date -u -v-29d +%Y-%m-%dT%H:%M:%SZ)"
    old="$(date -u -d '31 days ago' +%Y-%m-%dT%H:%M:%SZ 2> /dev/null || date -u -v-31d +%Y-%m-%dT%H:%M:%SZ)"

    run admission_circuit_breaker_open 3 "${today}"
    [ "$status" -eq 0 ]
    run admission_circuit_breaker_open 3 "${recent}"
    [ "$status" -eq 0 ]
    run admission_circuit_breaker_open 3 "${old}"
    [ "$status" -eq 1 ]
    run admission_circuit_breaker_open 2 "${today}"
    [ "$status" -eq 1 ]
    run admission_circuit_breaker_open 3 ""
    [ "$status" -eq 0 ]
    run admission_circuit_breaker_open 3 "garbage"
    [ "$status" -eq 0 ]
    run admission_circuit_breaker_open 3
    [ "$status" -eq 0 ]
}

@test "admission_read_budget_limits prefers budget file over defaults" {
    local budget_file

    budget_file="${GUARDS_TMP}/loop-budget.json"
    jq -nc '{loops:{"ci-sweeper":{max_runs_per_day:2,max_tokens_per_day:100}}}' > "${budget_file}"

    run admission_read_budget_limits "ci-sweeper" "${budget_file}" "5" "1000000"
    [ "$status" -eq 0 ]
    [ "$output" = "2 100" ]
}

@test "admission_budget_exceeded trips when the budget file is not a valid budget object" {
    local content budget_file="${GUARDS_TMP}/loop-budget.json"
    for content in '{"loops":{"ci-sweeper":{"max_cost_usd_per_day":1,}}}' '[]' '{"loops":[]}'; do
        printf '%s\n' "${content}" > "${budget_file}"
        run admission_budget_exceeded "ci-sweeper" "${budget_file}" "/nonexistent" "" ""
        [ "$status" -eq 0 ]
        [[ ${output} == *"caps are unknown"* ]]
    done
}

@test "admission_budget_exceeded trips when daily run count reaches max" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"ci-sweeper":{max_runs_per_day:1,max_tokens_per_day:1000000}}}' > "${budget_file}"
    printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"tokens_total\":10}" \
        > "${run_log}"

    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "5" "1000000"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily run budget exceeded"* ]]
}

@test "admission_budget_exceeded allows runs under the daily cap" {
    local budget_file run_log

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    jq -nc '{loops:{"ci-sweeper":{max_runs_per_day:5,max_tokens_per_day:1000000}}}' > "${budget_file}"
    : > "${run_log}"

    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "5" "1000000"
    [ "$status" -ne 0 ]
}

@test "admission_budget_exceeded trips when daily token count reaches max" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"ci-sweeper":{max_runs_per_day:100,max_tokens_per_day:100}}}' > "${budget_file}"
    printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"tokens_total\":100}" \
        > "${run_log}"

    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "5" "1000000"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily token budget exceeded"* ]]
}

@test "admission_budget_exceeded counts legacy pattern and tokens_estimate log entries" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"ci-sweeper":{max_runs_per_day:100,max_tokens_per_day:100}}}' > "${budget_file}"
    printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"pattern\":\"ci-sweeper\",\"tokens_estimate\":100}" \
        > "${run_log}"

    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "5" "1000000"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily token budget exceeded"* ]]
}

@test "admission_budget_exceeded applies a token-only limit when no run limit is configured" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/missing-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"tokens_total\":100}" \
        > "${run_log}"

    # Empty default_runs must not shift default_tokens into the run limit.
    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "" "100"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily token budget exceeded"* ]]
}

@test "admission_budget_exceeded excludes skipped entries from run aggregation" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/missing-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    {
        printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"outcome\":\"skipped\"}"
        printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"outcome\":\"skipped\"}"
        printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"outcome\":\"pr-created\"}"
    } > "${run_log}"

    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "2" "1000000"
    [ "$status" -ne 0 ]
}

@test "admission_budget_exceeded excludes skipped entries from token aggregation" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/missing-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"outcome\":\"skipped\",\"tokens_total\":100}" \
        > "${run_log}"

    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "100" "100"
    [ "$status" -ne 0 ]
}

@test "admission_budget_exceeded trips when daily cost reaches max" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"docs-updater":{max_runs_per_day:100,max_tokens_per_day:999999999,max_cost_usd_per_day:5}}}' > "${budget_file}"
    printf '%s\n' \
        "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"docs-updater\",\"tokens_total\":10,\"cost_usd\":3.2}" \
        "{\"run_id\":\"${today}T01:00:00Z\",\"loop_name\":\"docs-updater\",\"tokens_total\":10,\"cost_usd\":2.1}" \
        > "${run_log}"

    run admission_budget_exceeded "docs-updater" "${budget_file}" "${run_log}" "100" "999999999"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily cost budget exceeded"* ]]
}

@test "admission_budget_exceeded allows runs under the daily cost cap" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"docs-updater":{max_runs_per_day:100,max_tokens_per_day:999999999,max_cost_usd_per_day:5}}}' > "${budget_file}"
    printf '%s\n' \
        "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"docs-updater\",\"tokens_total\":10,\"cost_usd\":1.5}" \
        > "${run_log}"

    run admission_budget_exceeded "docs-updater" "${budget_file}" "${run_log}" "100" "999999999"
    [ "$status" -ne 0 ]
}

@test "admission_budget_exceeded falls back to tokens when the engine reports no cost" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"docs-updater":{max_runs_per_day:100,max_tokens_per_day:100,max_cost_usd_per_day:5}}}' > "${budget_file}"
    printf '%s\n' \
        "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"docs-updater\",\"tokens_total\":150}" \
        > "${run_log}"

    run admission_budget_exceeded "docs-updater" "${budget_file}" "${run_log}" "100" "100"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily token budget exceeded"* ]]
}

@test "admission_budget_exceeded reads cost from the nested usage object" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"docs-updater":{max_runs_per_day:100,max_tokens_per_day:999999999,max_cost_usd_per_day:2}}}' > "${budget_file}"
    printf '%s\n' \
        "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"docs-updater\",\"usage\":{\"cost_usd\":2.5}}" \
        > "${run_log}"

    run admission_budget_exceeded "docs-updater" "${budget_file}" "${run_log}" "100" "999999999"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily cost budget exceeded"* ]]
}

@test "admission_budget_exceeded still counts entries that carry target_key" {
    local budget_file run_log today

    budget_file="${GUARDS_TMP}/loop-budget.json"
    run_log="${GUARDS_TMP}/loop-run-log.md"
    today="$(date -u +%Y-%m-%d)"
    jq -nc '{loops:{"ci-sweeper":{max_runs_per_day:1,max_tokens_per_day:1000000}}}' > "${budget_file}"
    printf '%s\n' "{\"run_id\":\"${today}T00:00:00Z\",\"loop_name\":\"ci-sweeper\",\"tokens_total\":10,\"target_key\":\"entity:issue:7\"}" \
        > "${run_log}"

    run admission_budget_exceeded "ci-sweeper" "${budget_file}" "${run_log}" "5" "1000000"
    [ "$status" -eq 0 ]
    [[ $output == *"Daily run budget exceeded"* ]]
}

gate_json() {
    jq -nc --arg state "${1:-open}" --arg source "${2:-webhook}" --arg type "${3:-User}" --arg login "${4:-alice}" \
        --arg association "${5:-MEMBER}" --argjson mention_required "${6:-false}" --argjson mention_present "${7:-false}" \
        '{entity: {kind: "issue", number: 1, state: $state},
          actor: {login: $login, type: $type, association: $association},
          trigger: {source: $source, mention_required: $mention_required, mention_present: $mention_present},
          dedupe: {open_pr: null},
          domain_skip: {skip: false}}'
}

@test "admission_actor_is_bot is the one bot definition" {
    run admission_actor_is_bot "Bot" "x"
    [ "$status" -eq 0 ]
    run admission_actor_is_bot "User" "renovate[bot]"
    [ "$status" -eq 0 ]
    run admission_actor_is_bot "" "repo-maintenance-bot"
    [ "$status" -eq 0 ]
    run admission_actor_is_bot "" "app/renovate"
    [ "$status" -eq 0 ]
    run admission_actor_is_bot "User" "alice"
    [ "$status" -eq 1 ]
    run admission_actor_is_bot "" ""
    [ "$status" -eq 1 ]
}

@test "admission_evaluate_delivery refuses pr_push without a PR number and admits everything else" {
    local delivery
    run admission_evaluate_delivery pr_push ""
    [ "$(jq -r '.admit' <<< "${output}")" = "false" ]
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_number_missing" ]
    run admission_evaluate_delivery pr_push 0
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_number_missing" ]
    run admission_evaluate_delivery pr_push 12
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    for delivery in pr_create issue_comment issue_create none pr_review bogus; do
        run admission_evaluate_delivery "${delivery}" ""
        [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    done
}

@test "admission_evaluate_head admits a same-repository head only" {
    run admission_evaluate_head false
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate_head true
    [ "$(jq -r '.admit' <<< "${output}")" = "false" ]
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "head_untrusted" ]
    run admission_evaluate_head ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    run admission_evaluate_head "null"
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
}

@test "admission_evaluate_target refuses an open breaker, then a pending PR that is OPEN or unresolved, and admits a stale one" {
    local recent state
    recent="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    state="{\"consecutive_failures\":3,\"last_run\":\"${recent}\"}"
    run admission_evaluate_target "${state}" none
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "circuit_breaker" ]
    # The breaker is decided first even when a pending PR is also open.
    run admission_evaluate_target "{\"consecutive_failures\":3,\"last_run\":\"${recent}\",\"pending\":{\"pr\":7}}" OPEN
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "circuit_breaker" ]

    state='{"pending":{"pr":7,"sha":"abc"}}'
    run admission_evaluate_target "${state}" OPEN
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pending_pr" ]
    [[ $(jq -r '.detail' <<< "${output}") == *"#7 is open"* ]]
    run admission_evaluate_target "${state}" unknown
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pending_pr" ]
    [[ $(jq -r '.detail' <<< "${output}") == *"unresolved"* ]]
    for fact in CLOSED MERGED; do
        run admission_evaluate_target "${state}" "${fact}"
        [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    done
    run admission_evaluate_target '{}' none
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate_target '{"pending":{"pr":"7"}}' none
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
}

@test "admission_circuit_breaker_verdict fails closed on a counter that is not a count" {
    local value
    for value in '"abc"' '-1' '1.5' '[]'; do
        run admission_evaluate_target "{\"consecutive_failures\":${value}}" none
        [ "$(jq -r '.admit' <<< "${output}")" = "false" ]
        [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    done
    for value in '{}' '{"consecutive_failures":null}' '{"consecutive_failures":0}'; do
        run admission_evaluate_target "${value}" none
        [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    done
}

@test "admission_evaluate and admission_evaluate_target share one circuit breaker verdict" {
    local recent state gate
    recent="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    state="{\"consecutive_failures\":4,\"last_run\":\"${recent}\"}"
    gate='{"entity":{"kind":"issue","state":"open"},"trigger":{"source":"schedule"}}'
    run admission_evaluate "${gate}" "${state}"
    local from_evaluate="${output}"
    run admission_evaluate_target "${state}" none
    [ "${from_evaluate}" = "${output}" ]
}

@test "admission_actor_trusted accepts MEMBER OWNER COLLABORATOR only" {
    local value
    for value in MEMBER OWNER COLLABORATOR; do
        run admission_actor_trusted "${value}"
        [ "$status" -eq 0 ]
    done
    for value in CONTRIBUTOR NONE FIRST_TIME_CONTRIBUTOR ""; do
        run admission_actor_trusted "${value}"
        [ "$status" -eq 1 ]
        run admission_actor_trusted "${value}" false
        [ "$status" -eq 1 ]
    done
    run admission_actor_trusted "" true
    [ "$status" -eq 0 ]
}

@test "admission_evaluate trusts a repository owner without a trusted association" {
    local gate
    gate="$(gate_json open webhook User owner NONE | jq -c '.actor.repository_owner = true')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    gate="$(gate_json open webhook User someone NONE | jq -c '.actor.repository_owner = false')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "actor_untrusted" ]
    gate="$(gate_json open webhook Bot owner-bot NONE | jq -c '.actor.repository_owner = true')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "actor_untrusted" ]
}

@test "admission_evaluate admits a result without a gate" {
    run admission_evaluate "" '{}'
    [ "$status" -eq 0 ]
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate "null" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
}

@test "admission_evaluate fails closed on an unknown entity state and skips the check when none is reported" {
    run admission_evaluate "$(gate_json weird)" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    run admission_evaluate '{"entity":{"kind":"pr","number":1,"state":""}}' '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    run admission_evaluate '{"entity":{"kind":"issue","number":1}}' '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
}

@test "admission_evaluate refuses closed and merged entities" {
    run admission_evaluate "$(gate_json closed)" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "false" ]
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "entity_closed" ]
    run admission_evaluate "$(gate_json merged)" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "entity_closed" ]
}

@test "admission_evaluate refuses bot actors on webhook and dispatch, an untrusted association on webhook and dispatch, nothing on schedule" {
    run admission_evaluate "$(gate_json open webhook Bot bot-x MEMBER)" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "actor_untrusted" ]
    run admission_evaluate "$(gate_json open webhook User alice NONE)" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "actor_untrusted" ]
    run admission_evaluate "$(gate_json open dispatch Bot bot-x NONE)" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "actor_untrusted" ]
    run admission_evaluate "$(gate_json open dispatch User alice CONTRIBUTOR)" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "actor_untrusted" ]
    run admission_evaluate "$(gate_json open dispatch User alice MEMBER)" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate "$(gate_json open dispatch User alice "")" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate "$(gate_json open schedule Bot bot-x NONE)" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
}

@test "admission_evaluate refuses a webhook without the required mention" {
    run admission_evaluate "$(gate_json open webhook User alice MEMBER true false)" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "mention_missing" ]
    run admission_evaluate "$(gate_json open webhook User alice MEMBER true true)" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate "$(gate_json open dispatch User alice MEMBER true false)" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
}

@test "admission_evaluate refuses an entity an open PR already handles" {
    local gate
    gate="$(gate_json | jq -c '.dedupe.open_pr = 7')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pending_pr" ]
}

@test "admission_evaluate refuses while the circuit breaker is open" {
    local today
    today="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    run admission_evaluate "$(gate_json)" "{\"consecutive_failures\":3,\"last_run\":\"${today}\"}"
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "circuit_breaker" ]
    run admission_evaluate "$(gate_json)" "{\"consecutive_failures\":2,\"last_run\":\"${today}\"}"
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
}

@test "admission_evaluate reports a domain skip with a slug and checks in the fixed order" {
    local gate
    gate="$(gate_json | jq -c '.domain_skip = {skip: true, reason: "already_reviewed"}')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "domain:already_reviewed" ]
    gate="$(gate_json closed | jq -c '.domain_skip = {skip: true, reason: "x"}')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "entity_closed" ]
    gate="$(gate_json | jq -c '.domain_skip = {skip: true, reason: "Bad Reason"}')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "domain:detect" ]
}

@test "admission_evaluate scopes a pr entity once: from pr_scope, refused without it, skipped when the caller decided it" {
    local gate scope
    scope='{"isCrossRepository":false,"isDraft":true,"title":"","labels":[{"name":"loop-automation"}],"author":{"login":"alice","is_bot":false}}'
    gate="$(gate_json open dispatch User alice MEMBER | jq -c --argjson s "${scope}" '.entity.kind = "pr" | .pr_scope = $s')"
    run admission_evaluate "${gate}" '{}' "draft,label:loop-automation"
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_draft" ]
    run admission_evaluate "${gate}" '{}' "label:loop-automation"
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_label" ]
    run admission_evaluate "${gate}" '{}' ""
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    # The caller already decided the scope: the denylist and the head are not evaluated again.
    run admission_evaluate "${gate}" '{}' "draft" "true"
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]

    run admission_evaluate "$(jq -c '.pr_scope.isCrossRepository = true' <<< "${gate}")" '{}' "draft"
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "head_untrusted" ]
    run admission_evaluate "$(jq -c '.pr_scope.isCrossRepository = null' <<< "${gate}")" '{}' ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    run admission_evaluate "$(jq -c '.pr_scope.isCrossRepository = true | .entity.state = "closed"' <<< "${gate}")" '{}' ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "entity_closed" ]
    # The PR scope comes before the actor checks.
    run admission_evaluate "$(jq -c '.pr_scope.isCrossRepository = true | .actor.type = "Bot"' <<< "${gate}")" '{}' ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "head_untrusted" ]
    # The entity path has no bot allowlist: a bot author stays out of scope.
    run admission_evaluate "$(jq -c '.pr_scope.author = {"login":"renovate[bot]","is_bot":true}' <<< "${gate}")" '{}' ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_bot_author" ]

    run admission_evaluate "$(jq -c 'del(.pr_scope)' <<< "${gate}")" '{}' ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    run admission_evaluate "$(jq -c 'del(.pr_scope)' <<< "${gate}")" '{}' "" "true"
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate "$(gate_json)" '{}' ""
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
}

@test "admission_evaluate_pr_scope decides head origin, draft, wip title, label and bot author in one place" {
    local pr
    pr='{"number":1,"title":"fix","isCrossRepository":false,"isDraft":true,"author":{"login":"alice"},"labels":[{"name":"no-loop"}]}'
    run admission_evaluate_pr_scope "${pr}" "draft" ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_draft" ]
    run admission_evaluate_pr_scope "${pr}" " label:no-loop , " ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_label" ]
    run admission_evaluate_pr_scope "${pr}" "label:other" ""
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate_pr_scope '{"title":"WIP: x","isCrossRepository":false,"author":{"login":"alice"}}' "wip_title" ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_wip_title" ]
    run admission_evaluate_pr_scope '{"title":"Wipe cache","isCrossRepository":false,"author":{"login":"alice"}}' "wip_title" ""
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    # The head origin is decided first, whatever the tokens (an obsolete fork token changes nothing).
    run admission_evaluate_pr_scope '{"isCrossRepository":true,"author":{"login":"alice"}}' "" ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "head_untrusted" ]
    run admission_evaluate_pr_scope '{"isCrossRepository":true,"isDraft":true,"author":{"login":"alice"}}' "draft,fork" "" true
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "head_untrusted" ]
    run admission_evaluate_pr_scope '{"isCrossRepository":false,"author":{"login":"alice"}}' "fork" ""
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate_pr_scope '{"author":{"login":"alice"}}' "" ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    run admission_evaluate_pr_scope '{"isCrossRepository":"false","author":{"login":"alice"}}' "" ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "fact_missing" ]
    run admission_evaluate_pr_scope '{"title":"deps","isCrossRepository":false,"author":{"login":"dependabot","is_bot":true}}' "" ""
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_bot_author" ]
    run admission_evaluate_pr_scope '{"title":"deps","isCrossRepository":false,"author":{"login":"dependabot","is_bot":true}}' "" " dependabot , "
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate_pr_scope '{"title":"deps","isCrossRepository":false,"author":{"login":"dependabot","is_bot":true}}' "" "" true
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    run admission_evaluate_pr_scope '{"title":"deps","isCrossRepository":false,"isDraft":true,"author":{"login":"dependabot","is_bot":true}}' "draft" "" true
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pr_draft" ]
}

@test "admission_evaluate refuses an entity a review of this loop already covers" {
    local gate
    gate="$(gate_json | jq -c '.dedupe.reviewed = true')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "already_reviewed" ]
    gate="$(gate_json | jq -c '.dedupe.reviewed = false')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.admit' <<< "${output}")" = "true" ]
    gate="$(gate_json | jq -c '.dedupe.open_pr = 7 | .dedupe.reviewed = true')"
    run admission_evaluate "${gate}" '{}'
    [ "$(jq -r '.skip_reason' <<< "${output}")" = "pending_pr" ]
}

@test "admission_budget_exceeded fails closed on an unreadable logged token count without evaluating it" {
    local budget_file="${GUARDS_TMP}/loop-budget.json" log_file="${GUARDS_TMP}/run-log.md"

    jq -nc '{loops:{"docs-updater":{max_tokens_per_day:100}}}' > "${budget_file}"
    jq -nc --arg id "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg bad "a[\$(touch ${GUARDS_TMP}/ran)]" \
        '{run_id:$id,loop_name:"docs-updater",outcome:"unchanged",tokens_total:$bad}' > "${log_file}"

    run admission_budget_exceeded "docs-updater" "${budget_file}" "${log_file}" "" ""
    [ "$status" -eq 0 ]
    [ ! -e "${GUARDS_TMP}/ran" ]
}

@test "admission_budget_exceeded fails closed on a cap that is not a non-negative number" {
    local budget_file="${GUARDS_TMP}/loop-budget.json"

    jq -nc '{loops:{"docs-updater":{max_runs_per_day:0.5}}}' > "${budget_file}"
    run admission_budget_exceeded "docs-updater" "${budget_file}" "${GUARDS_TMP}/none" "" ""
    [ "$status" -eq 0 ]
    [[ $output == *"no readable caps"* ]]
}

@test "admission_budget_exceeded ignores an unreadable token count when no token cap is set" {
    local budget_file="${GUARDS_TMP}/loop-budget.json" log_file="${GUARDS_TMP}/run-log.md"

    jq -nc '{loops:{"docs-updater":{max_runs_per_day:10}}}' > "${budget_file}"
    jq -nc --arg id "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
        '{run_id:$id,loop_name:"docs-updater",outcome:"unchanged",tokens_total:"unknown"}' > "${log_file}"

    run admission_budget_exceeded "docs-updater" "${budget_file}" "${log_file}" "" ""
    [ "$status" -ne 0 ]
}

@test "admission_budget_exceeded fails closed when the usage field cannot be parsed" {
    local budget_file="${GUARDS_TMP}/loop-budget.json" log_file="${GUARDS_TMP}/run-log.md"

    jq -nc '{loops:{"docs-updater":{max_tokens_per_day:100}}}' > "${budget_file}"
    jq -nc --arg id "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
        '{run_id:$id,loop_name:"docs-updater",outcome:"unchanged",usage:"x",tokens_total:5000}' > "${log_file}"

    run admission_budget_exceeded "docs-updater" "${budget_file}" "${log_file}" "" ""
    [ "$status" -eq 0 ]
}

@test "admission_budget_exceeded fails closed under a cost cap when usage or cost is unreadable" {
    local budget_file="${GUARDS_TMP}/loop-budget.json" log_file="${GUARDS_TMP}/run-log.md" fields

    jq -nc '{loops:{"docs-updater":{max_cost_usd_per_day:1}}}' > "${budget_file}"
    for fields in '{"tokens_total":"unknown"}' '{"tokens_total":10,"cost_usd":"x"}'; do
        jq -nc --arg id "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson fields "${fields}" \
            '{run_id:$id,loop_name:"docs-updater",outcome:"unchanged"} + $fields' > "${log_file}"
        run admission_budget_exceeded "docs-updater" "${budget_file}" "${log_file}" "" ""
        [ "$status" -eq 0 ]
        [[ $output == *"usage is unknown"* ]]
    done
}

@test "admission_budget_exceeded reads a cost in exponent notation under a cost cap" {
    local budget_file="${GUARDS_TMP}/loop-budget.json" log_file="${GUARDS_TMP}/run-log.md"

    jq -nc '{loops:{"docs-updater":{max_cost_usd_per_day:1}}}' > "${budget_file}"
    printf '{"run_id":"%s","loop_name":"docs-updater","outcome":"unchanged","tokens_total":10,"cost_usd":1e-7}\n' \
        "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "${log_file}"
    run admission_budget_exceeded "docs-updater" "${budget_file}" "${log_file}" "" ""
    [ "$status" -eq 1 ]
}
