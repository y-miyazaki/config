#!/bin/bash
#######################################
# Description: Admission helpers shared by the branch and entity paths of loop-detect (budget, circuit breaker, actor and entity gate)
#
# Usage: loaded through the loop-detect internal/_init.sh (entry scripts: source "${SCRIPT_DIR}/internal/_init.sh")
#
# Output:
# - None (library file)
#
# Design Rules:
# - The budget check compares the caller caps with the daily runs and cost in loop-run-log.md
#######################################

#######################################
# admission_actor_is_bot: Return 0 when the actor is a bot
#
# Description:
#   The one bot definition. A detect script maps its source (event user.type, gh author.is_bot,
#   REST user.type, login) to the actor type and login and asks here.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Actor type (User | Bot; empty when unknown)
#   $2 - Actor login (optional)
#
# Outputs:
#   None
#
# Returns:
#   0 when the type is Bot or the login is a bot login (login bot, suffix -bot or [bot], prefix app/); 1 otherwise
#
#######################################
function admission_actor_is_bot {
    local type="${1:-}"
    local login="${2:-}"
    local lowered_type lowered_login

    lowered_type="$(tr '[:upper:]' '[:lower:]' <<< "${type}")"
    lowered_login="$(tr '[:upper:]' '[:lower:]' <<< "${login}")"
    [[ ${lowered_type} == "bot" ]] && return 0
    [[ ${lowered_login} == "bot" || ${lowered_login} == *"-bot" || ${lowered_login} == *"[bot]" || ${lowered_login} == app/* ]] && return 0
    return 1
}

#######################################
# admission_actor_trusted: Return 0 when the actor is trusted
#
# Description:
#   The one trusted-actor definition: a trusted author association, or the repository owner (an issues
#   payload carries no association for the sender, so a detect script reports the owner as a fact).
#   Repository visibility is never a trust signal: the same rule applies to every repository.
#
# Globals:
#   None
#
# Arguments:
#   $1 - author_association (empty when unknown)
#   $2 - "true" when the actor is the repository owner (optional)
#
# Outputs:
#   None
#
# Returns:
#   0 for MEMBER, OWNER or COLLABORATOR, or for the repository owner; 1 otherwise, including empty
#
#######################################
function admission_actor_trusted {
    [[ ${2:-} == "true" ]] && return 0
    case "${1:-}" in
        MEMBER | OWNER | COLLABORATOR) return 0 ;;
        *) return 1 ;;
    esac
}

#######################################
# admission_budget_exceeded: Return 0 when the daily run or cost budget is exceeded
#
# Description:
#   The caps come from the caller inputs; their defaults are declared only in ci-loop-caller.
#   A cap that is missing or not a non-negative number counts as exceeded (fail closed), and so does
#   a logged run of today whose usage or cost cannot be read. A run without a cost (an engine that
#   reports none) counts as zero USD, so only the run cap limits such an engine.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Loop name
#   $2 - Run log file path
#   $3 - Max runs per day (whole number)
#   $4 - Max cost in USD per day
#
# Outputs:
#   STDOUT: an ::error:: or ::warning:: line that states why the run is skipped
#
# Returns:
#   0 when the budget is exceeded, a cap is invalid or today's usage is unknown, 1 otherwise
#
#######################################
function admission_budget_exceeded {
    local loop_name="$1"
    local run_log_file="$2"
    local max_runs="$3"
    local max_cost="$4"
    local cost_regex='^[0-9]+(\.[0-9]+)?([eE][+-]?[0-9]+)?$'
    local today line log_date log_key log_outcome entry_cost
    local runs_today=0 cost_today=0

    # No leading zero: bash arithmetic would read it as octal.
    if [[ ! ${max_runs} =~ ^(0|[1-9][0-9]*)$ ]]; then
        echo "::error::budget_max_runs_per_day must be a whole number of 0 or more (got '${max_runs}'); skipping ${loop_name} because its cap is unknown"
        return 0
    fi
    if [[ ! ${max_cost} =~ ${cost_regex} ]]; then
        echo "::error::budget_max_cost_usd_per_day must be a number of 0 or more (got '${max_cost}'); skipping ${loop_name} because its cap is unknown"
        return 0
    fi

    today=$(date -u +%Y-%m-%d)
    if [[ -f ${run_log_file} ]]; then
        while IFS= read -r line; do
            log_date=$(jq -r '.run_id // ""' <<< "${line}" 2> /dev/null | cut -c1-10)
            log_key=$(jq -r '.loop_name // .pattern // ""' <<< "${line}" 2> /dev/null)
            log_outcome=$(jq -r '.outcome // ""' <<< "${line}" 2> /dev/null)
            [[ ${log_date} != "${today}" ]] && continue
            [[ ${log_key} != "${loop_name}" ]] && continue
            # Skipped entries record that detect declined to run (budget,
            # circuit breaker, no_changes). No agent ran and nothing was
            # spent, so they must not consume the daily budget — otherwise a
            # loop that only ever skips would exhaust its own cap.
            [[ ${log_outcome} == "skipped" ]] && continue
            runs_today=$((runs_today + 1))
            # The logger records unreadable usage as a non-numeric tokens_total and drops the cost with it.
            entry_cost=$(jq -r '
                if ((.usage // {}) | type) != "object" or ((.tokens_total // 0) | type) != "number" then
                    "unknown"
                else
                    (.cost_usd // .usage.cost_usd // 0)
                end
            ' <<< "${line}" 2> /dev/null || echo "unknown")
            if [[ ! ${entry_cost} =~ ${cost_regex} ]]; then
                echo "::warning::Run log has an unreadable usage or cost for ${loop_name}; skipping because today's usage is unknown"
                return 0
            fi
            cost_today="$(awk -v a="${cost_today}" -v b="${entry_cost}" 'BEGIN { printf "%.6f", a + b }')"
        done < <(grep -E '^\{' "${run_log_file}" 2> /dev/null || true)
    fi

    if [[ ${runs_today} -ge ${max_runs} ]]; then
        echo "::warning::Daily run budget exceeded for ${loop_name} (${runs_today}/${max_runs})"
        return 0
    fi
    if awk -v a="${cost_today}" -v b="${max_cost}" 'BEGIN { exit !(a >= b) }'; then
        echo "::warning::Daily cost budget exceeded for ${loop_name} (\$${cost_today}/\$${max_cost})"
        return 0
    fi
    return 1
}

#######################################
# admission_circuit_breaker_open: Return 0 while the circuit breaker blocks the target
#
# Description:
#   Open when consecutive_failures >= 3, but only while last_run is inside the 30-day
#   cooldown window (same window and field as prune_targets.sh). Once last_run is older,
#   one run is allowed through (half-open): a rejected result reopens the breaker for
#   another 30 days, an approved result resets the counter. A missing or invalid last_run
#   keeps the breaker open (fail-safe, same as prune_targets.sh).
#
# Globals:
#   None
#
# Arguments:
#   $1 - Consecutive failure count
#   $2 - Target last_run timestamp (optional; empty keeps the breaker open)
#
# Outputs:
#   None
#
# Returns:
#   0 when circuit breaker is open, 1 otherwise
#
#######################################
function admission_circuit_breaker_open {
    local consecutive="$1"
    local last_run="${2:-}"
    local cutoff

    [[ ${consecutive} -ge 3 ]] || return 1
    [[ ${last_run} =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2} ]] || return 0
    cutoff="$(retention_cutoff_date)"
    [[ ${last_run:0:10} < ${cutoff} ]] && return 1
    return 0
}

#######################################
# admission_circuit_breaker_verdict: Print the refusal when the target's circuit breaker is open or its counter is unreadable
#
# Description:
#   The one place that reads consecutive_failures and last_run from a target state and applies
#   admission_circuit_breaker_open. admission_evaluate and admission_evaluate_target both use it.
#   A counter that is not a whole number is a missing fact (fact_missing), never a closed breaker.
#
# Globals:
#   None
#
# Arguments:
#   $1 - target state JSON ({} when the target has no state)
#
# Outputs:
#   STDOUT: the refusal result object when the breaker is open or the counter is unreadable; nothing otherwise
#
# Returns:
#   0 when the target is refused (refusal printed); 1 otherwise
#
#######################################
function admission_circuit_breaker_verdict {
    local target_state="${1:-}"
    local consecutive last_run

    [[ -n ${target_state} ]] || target_state='{}'
    consecutive="$(jq -r '.consecutive_failures // 0' <<< "${target_state}")"
    last_run="$(jq -r '.last_run // ""' <<< "${target_state}")"
    if [[ ! ${consecutive} =~ ^[0-9]+$ ]]; then
        admission_result false "fact_missing" "consecutive_failures is not a count"
        return 0
    fi
    if admission_circuit_breaker_open "${consecutive}" "${last_run}"; then
        admission_result false "circuit_breaker" "consecutive_failures ${consecutive}"
        return 0
    fi
    return 1
}

#######################################
# admission_evaluate: Decide whether a run may proceed from the facts of a detect result
#
# Description:
#   Evaluates result.gate in this order; the first refusal wins (skip_reason in parentheses):
#     1. entity.state, when reported: closed or merged (entity_closed); not open, closed or merged (fact_missing)
#     2. PR scope (admission_evaluate_pr_scope), when pr_scope is reported: head origin, detect_pr_denylist tokens,
#        bot author. A pr entity without pr_scope is refused (fact_missing) unless the caller already decided the
#        PR scope (loop-detect decides it while listing PRs, before the checkout), so each PR is scoped once
#     3. Bot actor, on every source but schedule (actor_untrusted)
#     4. Trusted actor (admission_actor_trusted), required on a webhook and checked on other non-schedule
#        sources when an association is reported (actor_untrusted)
#     5. Required mention, on a webhook (mention_missing)
#     6. An open PR already handling the entity (pending_pr)
#     7. A review by this loop that already covers the entity, dedupe.reviewed (already_reviewed)
#     8. Circuit breaker on the target state (circuit_breaker; fact_missing when the counter is unreadable)
#     9. Detect-script domain skip (domain:<reason>)
#   A result without a gate is admitted, so detect scripts adopt the gate one at a time. A fact the script
#   does not report is not evaluated, except the PR scope of a pr entity (step 2).
#
# Globals:
#   None
#
# Arguments:
#   $1 - gate JSON (the detect result.gate object; empty or null means no gate)
#   $2 - target state JSON ({} when the target has no state; optional)
#   $3 - detect_pr_denylist tokens for a reported pr_scope (optional; empty applies no token)
#   $4 - "true" when the caller already decided the PR scope of this target (optional; default false)
#
# Outputs:
#   STDOUT: {"admit":bool,"skip_reason":string,"detail":string}; skip_reason is empty when admitted
#
# Returns:
#   0 always
#
#######################################
function admission_evaluate {
    local gate="${1:-}"
    local target_state="${2:-}"
    local pr_denylist="${3:-}"
    local pr_scope_decided="${4:-false}"
    local state source type login association repository_owner mention_required mention_present open_pr
    local domain_skip domain_reason breaker_verdict scope_verdict

    [[ -n ${target_state} ]] || target_state='{}'
    if [[ -z ${gate} || ${gate} == "null" ]] || ! jq -e 'type == "object"' <<< "${gate}" > /dev/null 2>&1; then
        admission_result true "" ""
        return 0
    fi

    if jq -e '.entity | type == "object" and has("state")' <<< "${gate}" > /dev/null 2>&1; then
        state="$(jq -r '.entity.state // ""' <<< "${gate}")"
        case "${state}" in
            open) ;;
            closed | merged)
                admission_result false "entity_closed" "entity state is ${state}"
                return 0
                ;;
            *)
                admission_result false "fact_missing" "entity.state is unknown (${state:-empty})"
                return 0
                ;;
        esac
    fi

    if [[ ${pr_scope_decided} != "true" ]]; then
        if jq -e '.pr_scope | type == "object"' <<< "${gate}" > /dev/null 2>&1; then
            scope_verdict="$(admission_evaluate_pr_scope "$(jq -c '.pr_scope' <<< "${gate}")" "${pr_denylist}" "")"
            if [[ $(jq -r '.admit' <<< "${scope_verdict}") != "true" ]]; then
                printf '%s\n' "${scope_verdict}"
                return 0
            fi
        elif jq -e '.entity.kind? == "pr"' <<< "${gate}" > /dev/null 2>&1; then
            admission_result false "fact_missing" "pr entity without pr_scope facts"
            return 0
        fi
    fi

    source="$(jq -r '.trigger.source // ""' <<< "${gate}")"
    if [[ ${source} != "schedule" ]]; then
        type="$(jq -r '.actor.type // ""' <<< "${gate}")"
        login="$(jq -r '.actor.login // ""' <<< "${gate}")"
        if admission_actor_is_bot "${type}" "${login}"; then
            admission_result false "actor_untrusted" "actor is a bot"
            return 0
        fi
    fi
    association="$(jq -r '.actor.association // ""' <<< "${gate}")"
    repository_owner="$(jq -r '.actor.repository_owner // false' <<< "${gate}")"
    if [[ ${source} == "webhook" || (${source} != "schedule" && -n ${association}) ]]; then
        if ! admission_actor_trusted "${association}" "${repository_owner}"; then
            admission_result false "actor_untrusted" "author association is not trusted"
            return 0
        fi
    fi
    if [[ ${source} == "webhook" ]]; then
        mention_required="$(jq -r '.trigger.mention_required // false' <<< "${gate}")"
        mention_present="$(jq -r '.trigger.mention_present // false' <<< "${gate}")"
        if [[ ${mention_required} == "true" && ${mention_present} != "true" ]]; then
            admission_result false "mention_missing" "required mention is absent"
            return 0
        fi
    fi

    open_pr="$(jq -r '.dedupe.open_pr // empty' <<< "${gate}")"
    if [[ -n ${open_pr} ]]; then
        admission_result false "pending_pr" "open PR #${open_pr} already handles the entity"
        return 0
    fi
    if [[ $(jq -r '.dedupe.reviewed // false' <<< "${gate}") == "true" ]]; then
        admission_result false "already_reviewed" "a review by this loop already exists"
        return 0
    fi

    if breaker_verdict="$(admission_circuit_breaker_verdict "${target_state}")"; then
        printf '%s\n' "${breaker_verdict}"
        return 0
    fi

    domain_skip="$(jq -r '.domain_skip.skip // false' <<< "${gate}")"
    if [[ ${domain_skip} == "true" ]]; then
        domain_reason="$(jq -r '.domain_skip.reason // ""' <<< "${gate}")"
        if [[ ! ${domain_reason} =~ ^[a-z0-9_]+$ ]]; then
            domain_reason="detect"
        fi
        admission_result false "domain:${domain_reason}" "detect script skipped the entity"
        return 0
    fi

    admission_result true "" ""
}

#######################################
# admission_evaluate_delivery: Decide whether the delivery has what it needs to run
#
# Description:
#   pr_push lands on an existing PR head, so a run without a PR number has nothing to land on.
#
# Globals:
#   None
#
# Arguments:
#   $1 - delivery (issue_comment | issue_create | none | pr_create | pr_push | pr_review)
#   $2 - detect_pr_number (PR number | empty | 0)
#
# Outputs:
#   STDOUT: {"admit":bool,"skip_reason":string,"detail":string}
#
# Returns:
#   0 always
#
#######################################
function admission_evaluate_delivery {
    local delivery="${1:-}"
    local detect_pr_number="${2:-}"

    if [[ ${delivery} == "pr_push" && (-z ${detect_pr_number} || ${detect_pr_number} == "0") ]]; then
        admission_result false "pr_number_missing" "delivery pr_push without detect_pr_number"
        return 0
    fi
    admission_result true "" ""
}

#######################################
# admission_evaluate_head: Decide whether a pull request head may run (same-repository heads only)
#
# Description:
#   The one fork definition. A loop runs a pull request head with secrets (the agent token) and lands
#   commits on it, so only a head in the base repository is admitted: pushing a branch there already
#   needs write access, which makes the head's author trusted. A fork head is refused on every loop and
#   cannot be re-enabled by caller configuration. An unknown fact fails closed. admission_evaluate_pr_scope
#   applies it as its first rule, so every PR is checked once, where its scope is decided.
#
# Globals:
#   None
#
# Arguments:
#   $1 - head_is_fork fact: true | false (anything else is unknown)
#
# Outputs:
#   STDOUT: {"admit":bool,"skip_reason":string,"detail":string}
#
# Returns:
#   0 always
#
#######################################
function admission_evaluate_head {
    case "${1:-}" in
        false) admission_result true "" "" ;;
        true) admission_result false "head_untrusted" "pull request head is in a fork" ;;
        *) admission_result false "fact_missing" "head_is_fork is unknown (${1:-empty})" ;;
    esac
}

#######################################
# admission_evaluate_pr_scope: Decide whether a pull request is in scope (head origin, draft, wip, label, bot author)
#
# Description:
#   The one definition of which PRs a run covers, from the PR facts in gh shape: loop-detect passes each PR
#   it lists (before any checkout), and admission_evaluate passes a detect script's result.gate.pr_scope.
#   Rules, first refusal wins:
#     1. Head origin: isCrossRepository through admission_evaluate_head (head_untrusted; fact_missing when absent)
#     2. detect_pr_denylist tokens: draft (pr_draft), wip_title (title starts with "wip" or "[wip]" as a word,
#        any case; pr_wip_title), label:<name> (pr_label); unknown tokens are ignored
#     3. Bot author (admission_actor_is_bot) unless in the bot allowlist (pr_bot_author); an explicit PR number
#        (scoped) means a human chose the PR, so author provenance never excludes it
#
# Globals:
#   None
#
# Arguments:
#   $1 - PR JSON object (isCrossRepository, isDraft, title, labels[].name, author.login, author.is_bot)
#   $2 - detect_pr_denylist tokens, comma-separated
#   $3 - Bot logins admitted while scanning, comma-separated
#   $4 - Scoped intake flag: "true" when an explicit PR number selected this PR (default false)
#
# Outputs:
#   STDOUT: {"admit":bool,"skip_reason":string,"detail":string}
#
# Returns:
#   0 always
#
#######################################
function admission_evaluate_pr_scope {
    local pr_json="${1:-}"
    local deny_csv="${2:-}"
    local allow_csv="${3:-}"
    local scoped="${4:-false}"
    local token item title login head_verdict author_type=""
    local -a tokens=() allowed=()

    head_verdict="$(admission_evaluate_head "$(jq -r '.isCrossRepository | if type == "boolean" then tostring else "" end' <<< "${pr_json}")")"
    if [[ $(jq -r '.admit' <<< "${head_verdict}") != "true" ]]; then
        printf '%s\n' "${head_verdict}"
        return 0
    fi

    text_split_csv "${deny_csv}" tokens
    for token in "${tokens[@]}"; do
        case "${token}" in
            draft)
                if [[ $(jq -r '.isDraft // false' <<< "${pr_json}") == "true" ]]; then
                    admission_result false "pr_draft" "pull request is a draft"
                    return 0
                fi
                ;;
            wip_title)
                title="$(jq -r '.title // ""' <<< "${pr_json}")"
                title="${title,,}"
                if [[ ${title} =~ ^[[:space:]]*(\[wip\]|wip([[:space:]:]|$)) ]]; then
                    admission_result false "pr_wip_title" "pull request title marks work in progress"
                    return 0
                fi
                ;;
            label:*)
                if jq -e --arg name "${token#label:}" '(.labels // [])[] | select(.name == $name)' <<< "${pr_json}" > /dev/null; then
                    admission_result false "pr_label" "pull request carries the ${token#label:} label"
                    return 0
                fi
                ;;
        esac
    done

    login="$(jq -r '.author.login // ""' <<< "${pr_json}")"
    [[ $(jq -r '.author.is_bot // false' <<< "${pr_json}") == "true" ]] && author_type="Bot"
    if [[ ${scoped} != "true" ]] && admission_actor_is_bot "${author_type}" "${login}"; then
        text_split_csv "${allow_csv}" allowed
        for item in "${allowed[@]}"; do
            if [[ ${login} == "${item}" ]]; then
                admission_result true "" ""
                return 0
            fi
        done
        admission_result false "pr_bot_author" "pull request author is a bot that is not allowlisted"
        return 0
    fi
    admission_result true "" ""
}

#######################################
# admission_evaluate_target: Decide from the target state and the pending PR state, before the detect script runs
#
# Description:
#   Detect gathers the facts (the stored target state and the live state of the pending PR) and this
#   function decides. Order: circuit breaker, then pending PR. A pending PR blocks while it is OPEN or
#   its state could not be resolved (fail closed); a CLOSED or MERGED pending PR is a stale cursor
#   that does not block.
#
# Globals:
#   None
#
# Arguments:
#   $1 - target state JSON ({} when the target has no state)
#   $2 - pending PR state fact: none | OPEN | CLOSED | MERGED | unknown
#
# Outputs:
#   STDOUT: {"admit":bool,"skip_reason":string,"detail":string}
#
# Returns:
#   0 always
#
#######################################
function admission_evaluate_target {
    local target_state="${1:-}"
    local pending_pr_state="${2:-none}"
    local breaker_verdict pending_pr

    [[ -n ${target_state} ]] || target_state='{}'
    if breaker_verdict="$(admission_circuit_breaker_verdict "${target_state}")"; then
        printf '%s\n' "${breaker_verdict}"
        return 0
    fi

    pending_pr="$(jq -r 'if (.pending.pr | type) == "number" then .pending.pr else empty end' <<< "${target_state}")"
    if [[ -n ${pending_pr} ]]; then
        case "${pending_pr_state}" in
            CLOSED | MERGED) ;;
            OPEN)
                admission_result false "pending_pr" "pending PR #${pending_pr} is open"
                return 0
                ;;
            *)
                admission_result false "pending_pr" "pending PR #${pending_pr} state is unresolved (${pending_pr_state})"
                return 0
                ;;
        esac
    fi
    admission_result true "" ""
}

#######################################
# admission_result: Print one admission result object
#
# Globals:
#   None
#
# Arguments:
#   $1 - admit (true | false)
#   $2 - skip_reason (empty when admitted)
#   $3 - detail (one line)
#
# Outputs:
#   STDOUT: {"admit":bool,"skip_reason":string,"detail":string}
#
# Returns:
#   0 always
#
#######################################
function admission_result {
    jq -nc --argjson admit "${1}" --arg skip_reason "${2}" --arg detail "${3}" \
        '{admit: $admit, skip_reason: $skip_reason, detail: $detail}'
}

#######################################
# admission_skip_detail: Build the one-line, redacted detail recorded with a skip reason
#
# Globals:
#   None
#
# Arguments:
#   $1 - Message text (a detect script message or a gate detail)
#
# Outputs:
#   STDOUT: the message on one line, redacted and cut to 300 characters
#
# Returns:
#   0 always
#
#######################################
function admission_skip_detail {
    local message="${1:-}"

    message="$(printf '%s' "${message}" | tr '\r\n' '  ')"
    message="$(redact_sensitive_text "${message}")"
    printf '%s' "${message:0:300}"
}
