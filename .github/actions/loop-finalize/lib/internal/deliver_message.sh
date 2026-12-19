#!/bin/bash
#######################################
# Description:
#   Deliver the message an agent or finalize_script left in LOOP_MESSAGE_DIR as the
#   one GitHub write of a loop run: an Issue comment (issue_comment) or a COMMENT
#   PR review (pr_review), with the loop marker first and Meta and the footer last.
#   Labels from message_labels.json are applied first, limited to the caller allowlist.
#   delivery issue_create instead opens one Issue per finding in issues.json
#   (deliver_issue_create.sh), skipping findings that already have an Issue.
#
# Usage:
#   source "${SCRIPT_DIR}/internal/_init.sh"
#   deliver_message_send
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - Message files are untrusted: their shape is checked again; an invalid file
#     delivers nothing (like a missing one) and lowers the outcome to unchanged
#   - Missing or blank text writes nothing to GitHub (no labels either) and writes
#     outcome=unchanged; a successful post writes no outcome
#   - The target number comes from target_json, and its kind must match the delivery
#   - Labels are applied before the post, so a failed label call leaves no stale text
#   - The review event is always COMMENT; only HTTP 422 with inline comments retries,
#     once, with fallback_body and no comments
#   - gh stderr is only passed to failure_record_write (which redacts it), never printed
#   - Every failure records failure_stage deliver_message and returns 1
#   - issue_create: see deliver_issue_create.sh (duplicates, limit, body size, labels)
#######################################

_DELIVER_MESSAGE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

#######################################
# deliver_message_apply_labels: Add and remove the allowlisted labels on an Issue or PR
#
# Globals:
#   GITHUB_REPOSITORY - owner/name
#   GH_TOKEN - Token for gh
#   LOOP_FAILURE_FILE - Failure record path
#
# Arguments:
#   $1 - Issue or PR number
#   $2 - message_labels.json path (already validated; may be missing)
#   $3 - Newline-separated label allowlist
#
# Outputs:
#   Warning annotations on stdout for labels outside the allowlist
#
# Returns:
#   0 on success (404 on DELETE counts as success); 1 on a failed gh call (recorded)
#
# Usage:
#   deliver_message_apply_labels 12 "${dir}/message_labels.json" "${FINALIZE_LABEL_ALLOWLIST}"
#
#######################################
function deliver_message_apply_labels {
    local number="$1"
    local labels_file="$2"
    local allowlist="${3:-}"
    local requested filtered rejected allow_json add_file err encoded
    local -a add_names=() encoded_names=()

    if [[ ! -f ${labels_file} ]]; then
        return 0
    fi
    requested="$(jq -c '{add: (.add // []), remove: (.remove // [])}' "${labels_file}")"
    if [[ $(jq -r '(.add + .remove) | length' <<< "${requested}") -eq 0 ]]; then
        return 0
    fi
    if [[ -z ${allowlist//[[:space:]]/} ]]; then
        echo "::warning::finalize_label_allowlist is empty; labels in message_labels.json are ignored"
        return 0
    fi

    allow_json="$(ensure_labels_parse_list "${allowlist}" | jq -R -s -c 'split("\n") | map(select(length > 0))')"
    filtered="$(jq -c --argjson a "${allow_json}" '
        {
            add: [.add[] | select(IN($a[]))],
            remove: [.remove[] | select(IN($a[]))],
            rejected: [(.add + .remove)[] | select(IN($a[]) | not)]
        }' <<< "${requested}")"
    rejected="$(jq -c '.rejected' <<< "${filtered}")"
    if [[ ${rejected} != "[]" ]]; then
        # JSON-encoded so a label name cannot inject a workflow command
        echo "::warning::Labels not in finalize_label_allowlist are skipped: ${rejected}"
    fi

    if [[ $(jq -r '.add | length' <<< "${filtered}") -gt 0 ]]; then
        mapfile -t add_names < <(jq -r '.add[]' <<< "${filtered}")
        if ! err="$(ensure_labels_repo "${add_names[@]}" 2>&1)"; then
            deliver_message_fail "${err}"
            return 1
        fi
        add_file="$(mktemp)"
        jq -c '{labels: .add}' <<< "${filtered}" > "${add_file}"
        if ! err="$(gh api -X POST "repos/${GITHUB_REPOSITORY}/issues/${number}/labels" --input "${add_file}" 2>&1 > /dev/null)"; then
            rm -f "${add_file}"
            deliver_message_fail "Failed to add labels on #${number}: ${err}"
            return 1
        fi
        rm -f "${add_file}"
    fi

    # @uri per element: names never reach the shell unencoded (no newline or slash splits)
    mapfile -t encoded_names < <(jq -r '.remove[] | @uri' <<< "${filtered}")
    for encoded in "${encoded_names[@]}"; do
        if ! err="$(gh api -X DELETE "repos/${GITHUB_REPOSITORY}/issues/${number}/labels/${encoded}" 2>&1 > /dev/null)"; then
            if [[ ${err} == *"HTTP 404"* ]]; then
                continue
            fi
            deliver_message_fail "Failed to remove label ${encoded} on #${number}: ${err}"
            return 1
        fi
    done
    return 0
}

#######################################
# deliver_message_build_body: Put the marker first (when missing) and Meta and the footer last
#
# Globals:
#   None
#
# Arguments:
#   $1 - Message text (already trimmed)
#   $2 - Loop marker (<!-- <loop_name>:v1 -->)
#   $3 - Meta block from loop_meta_build_block
#
# Outputs:
#   The body on stdout
#
# Returns:
#   0 always
#
# Usage:
#   body="$(deliver_message_build_body "${text}" "${marker}" "${meta_block}")"
#
#######################################
function deliver_message_build_body {
    local text="$1"
    local marker="$2"
    local meta_block="$3"

    if [[ ${text} != "${marker}"* ]]; then
        printf '%s\n' "${marker}"
    fi
    printf '%s\n\n%s\n' "${text}" "${meta_block}"
}

#######################################
# deliver_message_fail: Record a deliver_message failure and annotate it without gh stderr
#
# Globals:
#   LOOP_FAILURE_FILE - Failure record path (skipped when unset)
#
# Arguments:
#   $1 - Failure message (may hold gh stderr; redacted by failure_record_write)
#
# Outputs:
#   Error annotation on stdout
#
# Returns:
#   0 always
#
# Usage:
#   deliver_message_fail "Failed to post: ${err}"
#
#######################################
function deliver_message_fail {
    local message="$1"

    echo "::error::Deliver Message failed (failure_stage=deliver_message; see the loop-finalize failure_message output)"
    if [[ -n ${LOOP_FAILURE_FILE:-} ]]; then
        failure_record_write "deliver_message" "${message}" "${LOOP_FAILURE_FILE}"
    fi
}

#######################################
# deliver_message_link_ref: Commit to read and link repository paths at
#
# Description:
#   A PR review links at the reviewed commit (commit_id in review.json) when that
#   commit is available locally; everything else links at the checked-out HEAD.
#
# Globals:
#   None
#
# Arguments:
#   $1 - LOOP_MESSAGE_DIR
#
# Outputs:
#   Full commit SHA on stdout; empty when none can be resolved
#
# Returns:
#   0 always
#
#######################################
function deliver_message_link_ref {
    local dir="${1:-}"
    local commit_id=""

    if [[ -f "${dir}/review.json" ]]; then
        commit_id="$(jq -r '.commit_id // empty | strings' "${dir}/review.json" 2> /dev/null || true)"
    fi
    if [[ ${commit_id} =~ ^[0-9a-f]{40}$ ]]; then
        git cat-file -e "${commit_id}^{commit}" 2> /dev/null \
            || git fetch --no-tags --quiet --depth=1 origin "${commit_id}" > /dev/null 2>&1 || true
    fi
    if [[ ${commit_id} =~ ^[0-9a-f]{40}$ ]] && git cat-file -e "${commit_id}^{commit}" 2> /dev/null; then
        printf '%s' "${commit_id}"
        return 0
    fi
    git rev-parse HEAD 2> /dev/null || true
}

#######################################
# deliver_message_post_issue_comment: Post one Issue comment from a body file
#
# Globals:
#   GITHUB_REPOSITORY - owner/name
#   GH_TOKEN - Token for gh
#   LOOP_FAILURE_FILE - Failure record path
#
# Arguments:
#   $1 - Issue number
#   $2 - Body file (marker, text, Meta, footer)
#
# Outputs:
#   Notice annotation on success
#
# Returns:
#   0 on success; 1 on failure (recorded)
#
# Usage:
#   deliver_message_post_issue_comment 12 "${body_file}"
#
#######################################
function deliver_message_post_issue_comment {
    local number="$1"
    local body_file="$2"
    local err

    if ! err="$(gh issue comment "${number}" --repo "${GITHUB_REPOSITORY}" --body-file "${body_file}" 2>&1 > /dev/null)"; then
        deliver_message_fail "Failed to post the loop comment on #${number}: ${err}"
        return 1
    fi
    echo "::notice title=loop-deliver::Posted the loop comment on #${number}"
    return 0
}

#######################################
# deliver_message_post_pr_review: Post one COMMENT review; retry once without comments on HTTP 422
#
# Globals:
#   GITHUB_REPOSITORY - owner/name
#   GH_TOKEN - Token for gh
#   LOOP_FAILURE_FILE - Failure record path
#
# Arguments:
#   $1 - PR number
#   $2 - Review file {body, commit_id?, comments, fallback_body} (bodies already carry
#        the marker, Meta, and footer; fallback_body is empty when none was given)
#
# Outputs:
#   Notice or warning annotations
#
# Returns:
#   0 on success; 1 on failure (recorded)
#
# Usage:
#   deliver_message_post_pr_review 7 "${review_file}"
#
#######################################
function deliver_message_post_pr_review {
    local number="$1"
    local review_file="$2"
    local payload err

    payload="$(mktemp)"
    jq -c '{body, comments, event: "COMMENT"} + (if .commit_id then {commit_id} else {} end)' \
        "${review_file}" > "${payload}"
    if err="$(gh api -X POST "repos/${GITHUB_REPOSITORY}/pulls/${number}/reviews" --input "${payload}" 2>&1 > /dev/null)"; then
        rm -f "${payload}"
        echo "::notice title=loop-deliver::Posted the COMMENT review on PR #${number}"
        return 0
    fi

    # Only a 422 (an inline position GitHub rejects) is fixed by moving the findings
    # to the body; auth, rate-limit, and server errors would fail the same way again.
    if [[ ${err} == *"HTTP 422"* ]] && jq -e '(.comments | length) > 0 and .fallback_body != ""' "${review_file}" > /dev/null; then
        echo "::warning::The review with inline comments was rejected (HTTP 422) on PR #${number}; retrying with fallback_body"
        jq -c '{body: .fallback_body, event: "COMMENT"} + (if .commit_id then {commit_id} else {} end)' \
            "${review_file}" > "${payload}"
        if err="$(gh api -X POST "repos/${GITHUB_REPOSITORY}/pulls/${number}/reviews" --input "${payload}" 2>&1 > /dev/null)"; then
            rm -f "${payload}"
            echo "::notice title=loop-deliver::Posted the COMMENT review on PR #${number} (fallback_body)"
            return 0
        fi
    fi
    rm -f "${payload}"
    deliver_message_fail "Failed to post the review on PR #${number}: ${err}"
    return 1
}

#######################################
# deliver_message_redact_comments: Print the inline comments of a review file with each body redacted
#
# Globals:
#   None
#
# Arguments:
#   $1 - Review file {comments?}
#
# Outputs:
#   The comments array as compact JSON on stdout ([] when absent)
#
# Returns:
#   0
#######################################
function deliver_message_redact_comments {
    local review_file="$1"
    local comments count i body

    comments="$(jq -c '.comments // []' "${review_file}")"
    count="$(jq 'length' <<< "${comments}")"
    for ((i = 0; i < count; i++)); do
        body="$(jq -r --argjson i "${i}" '.[$i].body // "" | if type == "string" then . else "" end' <<< "${comments}")"
        [[ -n ${body} ]] || continue
        comments="$(jq -c --argjson i "${i}" --arg b "$(redact_sensitive_text "${body}")" '.[$i].body = $b' <<< "${comments}")"
    done
    printf '%s' "${comments}"
}

#######################################
# deliver_message_send: Deliver message.md or review.json, with labels, as one GitHub write
#
# Globals:
#   DELIVERY - issue_comment | issue_create | pr_review (anything else does nothing)
#   LOOP_MESSAGE_DIR - Directory holding message.md / review.json / message_labels.json
#   LOOP_NAME - Loop name for the marker
#   TARGET_JSON - Target JSON with entity.handoff_key or key
#   FINALIZE_LABEL_ALLOWLIST - Newline-separated label allowlist
#   OUTCOME - Planned outcome (Meta row)
#   VERDICT - Checker verdict (Meta row)
#   AGENT_ENGINE - Engine slug (Meta row)
#   USAGE_JSON - usage_json (Meta rows)
#   RUN_URL - Loop run URL (Meta row)
#   GITHUB_REPOSITORY - owner/name
#   GH_TOKEN - Token for gh
#   LOOP_FAILURE_FILE - Failure record path
#   GITHUB_OUTPUT - Receives outcome=unchanged when nothing is delivered
#
# Arguments:
#   None
#
# Outputs:
#   Notice, warning, and error annotations on stdout
#
# Returns:
#   0 on success or when there is nothing to deliver; 1 on failure (recorded)
#
# Usage:
#   deliver_message_send
#
#######################################
function deliver_message_send {
    local delivery="${DELIVERY:-}"
    local dir="${LOOP_MESSAGE_DIR:-}"
    local marker="<!-- ${LOOP_NAME:-}:v1 -->"
    local labels_file="${dir}/message_labels.json"
    local text="" fallback="" number meta_block out_file rc link_ref comments_file=""

    case "${delivery}" in
        issue_create)
            deliver_issue_create_run
            return $?
            ;;
        issue_comment)
            if [[ -f "${dir}/message.md" ]]; then
                text="$(cat "${dir}/message.md")"
            fi
            ;;
        pr_review)
            if [[ -f "${dir}/review.json" ]]; then
                if ! jq -e '
                    type == "object"
                    and ((.body // "") | type == "string")
                    and ((.fallback_body // "") | type == "string")
                    and ((.commit_id // "") | type == "string")
                    and ((.comments // []) | type == "array")
                ' "${dir}/review.json" > /dev/null 2>&1; then
                    echo "::warning::review.json is invalid; nothing is delivered"
                else
                    text="$(jq -r '.body // ""' "${dir}/review.json")"
                    fallback="$(jq -r '.fallback_body // ""' "${dir}/review.json")"
                fi
            fi
            ;;
        *)
            return 0
            ;;
    esac

    # Trim surrounding whitespace so blank text delivers nothing
    text="${text#"${text%%[![:space:]]*}"}"
    text="${text%"${text##*[![:space:]]}"}"
    fallback="${fallback#"${fallback%%[![:space:]]*}"}"
    fallback="${fallback%"${fallback##*[![:space:]]}"}"

    # Agent text goes to a public Issue or PR; redact secrets first, as render_pr_body does
    if [[ -n ${text} ]]; then
        text="$(redact_sensitive_text "${text}")"
    fi
    if [[ -n ${fallback} ]]; then
        fallback="$(redact_sensitive_text "${fallback}")"
    fi

    if [[ -n ${text} ]]; then
        link_ref="$(deliver_message_link_ref "${dir}")"
        text="$(python3 -I "${_DELIVER_MESSAGE_DIR}/linkify.py" --tracked --ref "${link_ref}" <<< "${text}" 2> /dev/null || printf '%s' "${text}")"
        if [[ -n ${fallback} ]]; then
            fallback="$(python3 -I "${_DELIVER_MESSAGE_DIR}/linkify.py" --tracked --ref "${link_ref}" <<< "${fallback}" 2> /dev/null || printf '%s' "${fallback}")"
        fi
    fi

    if [[ -n ${text} && -f ${labels_file} ]] && ! jq -e '
        type == "object"
        and ((.add // []) | type == "array" and all(type == "string"))
        and ((.remove // []) | type == "array" and all(type == "string"))
    ' "${labels_file}" > /dev/null 2>&1; then
        echo "::warning::message_labels.json is invalid; nothing is delivered"
        text=""
    fi

    if [[ -z ${text} ]]; then
        echo "::notice title=loop-deliver::No ${delivery} text to deliver; outcome is unchanged"
        if [[ -n ${GITHUB_OUTPUT:-} ]]; then
            echo "outcome=unchanged" >> "${GITHUB_OUTPUT}"
        fi
        return 0
    fi

    if ! number="$(deliver_message_target_number "${delivery}" "${TARGET_JSON:-}")"; then
        deliver_message_fail "target_json handoff key does not match delivery ${delivery}"
        return 1
    fi

    loop_meta_reset
    meta_block="$(loop_meta_build_block "${OUTCOME:-}" "${VERDICT:-}" "" "${AGENT_ENGINE:-}" "${USAGE_JSON:-}" "${RUN_URL:-}")"

    if ! deliver_message_apply_labels "${number}" "${labels_file}" "${FINALIZE_LABEL_ALLOWLIST:-}"; then
        return 1
    fi

    out_file="$(mktemp)"
    if [[ ${delivery} == "issue_comment" ]]; then
        deliver_message_build_body "${text}" "${marker}" "${meta_block}" > "${out_file}"
        rc=0
        deliver_message_post_issue_comment "${number}" "${out_file}" || rc=$?
    else
        # The comments go in by file: one argv string is capped at 128 KiB and many inline comments exceed it
        comments_file="$(mktemp)"
        deliver_message_redact_comments "${dir}/review.json" > "${comments_file}"
        jq -c \
            --slurpfile comments "${comments_file}" \
            --arg body "$(deliver_message_build_body "${text}" "${marker}" "${meta_block}")" \
            --arg fallback "${fallback}" \
            --arg fallback_body "$(deliver_message_build_body "${fallback}" "${marker}" "${meta_block}")" \
            '{
                body: $body,
                comments: $comments[0],
                fallback_body: (if $fallback == "" then "" else $fallback_body end)
            } + (if (.commit_id // "") != "" then {commit_id: .commit_id} else {} end)' \
            "${dir}/review.json" > "${out_file}"
        rc=0
        deliver_message_post_pr_review "${number}" "${out_file}" || rc=$?
    fi
    rm -f "${out_file}" "${comments_file}"
    return "${rc}"
}

#######################################
# deliver_message_target_number: Read the Issue/PR number for a delivery from target_json
#
# Globals:
#   None
#
# Arguments:
#   $1 - delivery (issue_comment | pr_review)
#   $2 - target_json (entity.handoff_key, else key: entity:issue:<n> | entity:pr:<n>)
#
# Outputs:
#   The number on stdout
#
# Returns:
#   0 when the key is valid and its kind matches the delivery; 1 otherwise
#
# Usage:
#   number="$(deliver_message_target_number issue_comment "${TARGET_JSON}")"
#
#######################################
function deliver_message_target_number {
    local delivery="$1"
    local target_json="${2:-}"
    local key expected

    case "${delivery}" in
        issue_comment) expected="issue" ;;
        pr_review) expected="pr" ;;
        *) return 1 ;;
    esac
    key="$(jq -r '(.entity.handoff_key // .key) // empty | strings' <<< "${target_json}" 2> /dev/null || true)"
    if [[ ${key} =~ ^entity:(issue|pr):([1-9][0-9]*)$ && ${BASH_REMATCH[1]} == "${expected}" ]]; then
        printf '%s' "${BASH_REMATCH[2]}"
        return 0
    fi
    return 1
}
