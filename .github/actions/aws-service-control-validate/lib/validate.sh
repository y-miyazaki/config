#!/bin/bash
#######################################
# Description:
#   Validate AWS service control action and resolve target JSON for control jobs.
#
# Usage:
#   ACTION=start AUTO_DISCOVER=true DISCOVERED_B64=... bash lib/validate.sh
#
# Design Rules:
#   - action must be start or stop
#   - auto_discover reads base64 candidates [{"item":<target>,"match":[<string>...],"label":"<log text>"}]
#     and keeps the items that pass EXCLUDE_PATTERNS / INCLUDE_PATTERNS (substring match on any "match" string)
#   - EXCLUDE_PATTERNS / INCLUDE_PATTERNS must be JSON arrays; any other value fails closed (never ignored)
#   - manual mode uses MANUAL_TARGETS_JSON
#   - empty targets emit targets=[] without failing; auto_discover with an empty DISCOVERED_B64 fails closed
#
# Output:
#   action and targets on GITHUB_OUTPUT
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# check_service_control_inputs: Validate action and resolve targets JSON
#
# Globals:
#   ACTION - start|stop
#   AUTO_DISCOVER - true|false
#   DISCOVERED_B64 - Base64 discovered candidates
#   EXCLUDE_PATTERNS - JSON array of substrings; a candidate matching any is dropped (optional)
#   INCLUDE_PATTERNS - JSON array of substrings; when non-empty a candidate must match one (optional)
#   INPUT_FIELD_NAME - Field name for JSON errors
#   MANUAL_TARGETS_JSON - Manual targets JSON
#   RESOURCE_LABEL - Human-readable resource label
#   GITHUB_OUTPUT - GitHub Actions output file
#
# Arguments:
#   None
#
# Outputs:
#   Writes action and targets to GITHUB_OUTPUT
#
# Returns:
#   Exits non-zero on invalid action or JSON
#
#######################################
function check_service_control_inputs {
    local jq_err=""
    local sanitized_targets=""
    local target_count=""

    if [[ ${ACTION} != "start" && ${ACTION} != "stop" ]]; then
        echo "❌ Error: action must be 'start' or 'stop', got '${ACTION}'" >&2
        return 1
    fi
    echo "action=${ACTION}" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
    echo "✅ Action validated: ${ACTION}"

    local target_json=""

    if [[ ${AUTO_DISCOVER} == "true" ]]; then
        # Unverifiable: fail closed. Discovery emits "[]" for no resources, so empty means the job output was lost.
        if [[ -z ${DISCOVERED_B64:-} ]]; then
            echo "❌ Error: discovered_b64 is empty. The runner drops a job output that contains a masked value (for example a resource name with the AWS account ID); see the discover job warnings, or set the targets manually" >&2
            return 1
        fi
        filter_candidates "$(printf '%s' "${DISCOVERED_B64}" | base64 --decode)" || return 1
        target_json="${FILTERED_TARGETS_JSON}"
        echo "Using auto-discovered ${RESOURCE_LABEL}"
    else
        target_json="${MANUAL_TARGETS_JSON}"
        echo "Using manually specified ${RESOURCE_LABEL}"
    fi

    if ! jq_err=$(printf '%s' "${target_json}" | jq empty 2>&1); then
        echo "❌ Error: ${INPUT_FIELD_NAME} is not valid JSON: ${jq_err}" >&2
        return 1
    fi

    # An object, string or number would become a bogus matrix (its "length" is not a target count)
    if ! printf '%s' "${target_json}" | jq -es 'length == 1 and (.[0] | type == "array")' > /dev/null 2>&1; then
        echo "❌ Error: ${INPUT_FIELD_NAME} is not a JSON array" >&2
        return 1
    fi

    target_count=$(printf '%s' "${target_json}" | jq '. | length')
    if [[ ${target_count} -eq 0 ]]; then
        echo "⚠️  Warning: No ${RESOURCE_LABEL} found (skipping control)" >&2
        {
            echo "targets<<TARGETS_EOF"
            echo "[]"
            echo "TARGETS_EOF"
        } >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
        return 0
    fi

    sanitized_targets=$(printf '%s' "${target_json}" | jq -c '.')
    {
        echo "targets<<TARGETS_EOF"
        printf '%s\n' "${sanitized_targets}"
        echo "TARGETS_EOF"
    } >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
    echo "✅ Target ${RESOURCE_LABEL} count: ${target_count}"
    printf '%s' "${sanitized_targets}" | jq .
}

#######################################
# filter_candidates: Apply exclude then include patterns to discovered candidates
#
# Globals:
#   EXCLUDE_PATTERNS, INCLUDE_PATTERNS - JSON arrays (optional)
#   FILTERED_TARGETS_JSON - set to the JSON array of kept items
#
# Arguments:
#   $1 - candidates JSON array
#
# Outputs:
#   Per-candidate log lines on stdout
#
# Returns:
#   0; 1 when the candidates are not a JSON array of {item, match, label} or a pattern input is not a JSON array
#######################################
function filter_candidates {
    local exclude_json
    local include_json
    local result

    if ! printf '%s' "$1" | jq -e 'type == "array" and all(.[]; type == "object" and has("item") and has("label") and (.match | type == "array" and all(.[]; type == "string")))' > /dev/null 2>&1; then
        echo "❌ Error: discovered candidates are not a JSON array of {item, match, label}" >&2
        return 1
    fi
    exclude_json=$(normalize_patterns "${EXCLUDE_PATTERNS:-[]}" exclude_patterns) || return 1
    include_json=$(normalize_patterns "${INCLUDE_PATTERNS:-[]}" include_patterns) || return 1

    # One jq pass decides every candidate: exclude first, then include; logs and kept items come back together
    result=$(printf '%s' "$1" | jq -c --argjson exclude "${exclude_json}" --argjson include "${include_json}" '
        def first_hit($patterns; $match): first($patterns[] | select(. as $p | any($match[]; contains($p)))) // null;
        reduce .[] as $c ({logs: [], items: []};
            first_hit($exclude; $c.match) as $excluded
            | if $excluded != null then
                .logs += ["  ⊖ Excluding: \($c.label) [matched exclude pattern: \($excluded | tojson)]"]
              elif ($include | length) > 0 and first_hit($include; $c.match) == null then
                .logs += ["  ⊖ Skipping: \($c.label) [no include pattern matched]"]
              else
                .logs += ["  ✓ Discovered: \($c.label)"] | .items += [$c.item]
              end)') || return 1
    printf '%s' "${result}" | jq -r '.logs[]' || return 1
    FILTERED_TARGETS_JSON=$(printf '%s' "${result}" | jq -c '.items') || return 1
}

#######################################
# normalize_patterns: Reduce a patterns value to a compact JSON array of strings
#
# Arguments:
#   $1 - patterns value
#   $2 - input name for the error
#
# Outputs:
#   Compact JSON array of the non-empty string elements; an error on stderr when the value is not a JSON array
#
# Returns:
#   0; 1 when the value is not a JSON array (fail closed: ignoring a bad exclude list would stop everything)
#######################################
function normalize_patterns {
    if ! printf '%s' "$1" | jq -ce 'if type == "array" then [.[] | strings | select(. != "")] else error end' 2> /dev/null; then
        echo "❌ Error: $2 is not a JSON array" >&2
        return 1
    fi
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    check_service_control_inputs || exit $?
fi
