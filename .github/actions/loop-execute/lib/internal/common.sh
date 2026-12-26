#!/bin/bash
#######################################
# Description: Shared prompt and parsing utilities for loop-execute
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by other scripts)
#
# Design Rules:
# - Prompt defaults are applied only when caller env vars are empty
# - Template placeholders use {{key}} syntax
#######################################

#######################################
# common_check_agent_report_check: Reject unknown agent_report_check values
#
# Description:
#   An empty value skips the deterministic report check by design. Any other value
#   must be paths or commits; a typo fails closed instead of silently skipping.
#
# Globals:
#   AGENT_REPORT_CHECK - empty, paths, or commits (read)
#
# Arguments:
#   None
#
# Outputs:
#   Error annotation on stderr when the value is unknown
#
# Returns:
#   0 when the value is empty, paths, or commits; 1 otherwise
#
#######################################
function common_check_agent_report_check {
    case "${AGENT_REPORT_CHECK:-}" in
        "" | commits | paths) return 0 ;;
        *)
            echo "::error::agent_report_check must be empty, paths, or commits; got: '${AGENT_REPORT_CHECK}'" >&2
            return 1
            ;;
    esac
}

#######################################
# common_check_agent_unchanged_verdict: Require an explicit unchanged verdict
#
# Description:
#   AGENT_UNCHANGED_VERDICT is the verdict when the maker produces no file
#   changes. loop-execute runs only at L2/L3, where the value is required and
#   detect has already validated it, so there is no default: an empty or
#   unrecognized value is a configuration error rather than an implicit REJECT.
#
# Globals:
#   AGENT_UNCHANGED_VERDICT - APPROVE or REJECT (read)
#
# Arguments:
#   None
#
# Outputs:
#   Error annotation on stderr when the value is missing or invalid
#
# Returns:
#   0 when the value is APPROVE or REJECT, 1 otherwise
#
#######################################
function common_check_agent_unchanged_verdict {
    case "${AGENT_UNCHANGED_VERDICT:-}" in
        APPROVE | REJECT) return 0 ;;
        *)
            echo "::error::agent_unchanged_verdict is required (APPROVE or REJECT); got: '${AGENT_UNCHANGED_VERDICT:-}'" >&2
            return 1
            ;;
    esac
}

#######################################
# common_load_default_prompts: Apply built-in prompt defaults
#
# Description:
#   Fills empty PROMPT_* env vars with loop-execute defaults. The mode prompts carry state only (mode,
#   attempt, prior rejections): the checker skill owns the decision rules, and PROMPT_VERIFIER_TASK
#   holds a short version for a run without the skill.
#
# Globals:
#   PROMPT_IMPLEMENTER_FEEDBACK - Maker retry template
#   PROMPT_VERIFIER_FINAL - Execute-owned notice added to the last attempt
#   PROMPT_VERIFIER_INITIAL - Execute-owned INITIAL mode intro
#   PROMPT_VERIFIER_REGRESSION - Execute-owned REGRESSION mode body
#   PROMPT_VERIFIER_TASK - Optional task override (empty when a checker skill is bound)
#   PROMPT_VERIFIER_OUTPUT_CONTRACT - Optional output-contract override
#   PROMPT_VERIFIER_DEFAULT_CRITERIA - Fallback criteria when skill files are missing
#   VERIFIER_SKILL_ROOT - Bound checker skill directory (caller name)
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function common_load_default_prompts {
    if [[ -z ${PROMPT_IMPLEMENTER_FEEDBACK:-} ]]; then
        PROMPT_IMPLEMENTER_FEEDBACK=$'{{base_prompt}}\n\n## Checker Feedback (must address)\n\nPrevious attempt(s) were REJECTED. Edit **only** the files listed under **Files** and apply each **Required fix**:\n\n{{feedback}}\n\nAfter editing, your changes must be written to disk. Do not make unrelated changes.'
    fi

    verifier_skill_bind

    if [[ -z ${PROMPT_VERIFIER_FINAL:-} ]]; then
        PROMPT_VERIFIER_FINAL=$'This is the last attempt: no retry follows this verdict.'
    fi
    if [[ -z ${PROMPT_VERIFIER_INITIAL:-} ]]; then
        PROMPT_VERIFIER_INITIAL=$'You are in INITIAL verification mode (attempt {{attempt}} of {{max_attempts}}).\nNo checker has judged this branch yet.'
    fi
    if [[ -z ${PROMPT_VERIFIER_REGRESSION:-} ]]; then
        PROMPT_VERIFIER_REGRESSION=$'You are in REGRESSION verification mode (attempt {{attempt}} of {{max_attempts}}).\n\n### Prior Open Rejections\n\n{{open_rejections}}\n\n### This Attempt\047s Delta\n```\n{{attempt_delta}}\n```'
    fi

    if [[ -n ${VERIFIER_SKILL_ROOT:-} && -f ${VERIFIER_SKILL_ROOT}/SKILL.md ]]; then
        return 0
    fi

    if [[ -z ${PROMPT_VERIFIER_TASK:-} ]]; then
        PROMPT_VERIFIER_TASK=$'Review the changes produced by the loop maker agent and determine whether they should be merged.\n\nREJECT only for a blocker, and report every blocker in one verdict: a broken criterion; a factual error; a prior open rejection that is still unfixed; a secret or credential added or exposed; a test, assertion, or check disabled or weakened to pass; a change that does not address the stated target or touches files unrelated to it. Style, preference, and optional improvements are never a reason to REJECT.'
        if [[ -n ${AGENT_CHECKER_SKILL_NAME:-} ]]; then
            echo "::warning::checker skill SKILL.md unavailable; using embedded task fallback" >&2
        fi
    fi
    if [[ -z ${PROMPT_VERIFIER_OUTPUT_CONTRACT:-} ]]; then
        PROMPT_VERIFIER_OUTPUT_CONTRACT=$'## Output (machine-readable — required)\n\nEnd your response with a single fenced JSON block (no prose after it):\n\n```json\n{\n  "verdict": "APPROVE",\n  "reason": "one-line summary"\n}\n```\n\nor on REJECT:\n\n```json\n{\n  "verdict": "REJECT",\n  "files": ["path/to/file"],\n  "issue": "what is factually wrong",\n  "fix": "specific change the maker must make",\n  "reason": "one-line summary for logs"\n}\n```\n\nRules:\n- "verdict" must be "APPROVE" or "REJECT"\n- On REJECT, "files" (array), "issue", "fix", and "reason" are required\n- Use repo-relative paths in files'
        if [[ -n ${AGENT_CHECKER_SKILL_NAME:-} ]]; then
            echo "::warning::checker skill output contract unavailable; using embedded fallback" >&2
        fi
    fi
    if [[ -z ${PROMPT_VERIFIER_DEFAULT_CRITERIA:-} ]]; then
        PROMPT_VERIFIER_DEFAULT_CRITERIA=$'## Criteria for APPROVE\n\nALL of the following must be true:\n1. Changes are consistent with the codebase\n2. No sensitive information is exposed\n3. No files outside the expected scope are modified\n4. Changes are coherent and non-destructive\n\n## Criteria for REJECT\n\nANY of the following triggers REJECT:\n- Changes outside expected scope\n- Factual inaccuracies or hallucinated content\n- Sensitive data exposure\n- Gratuitous or unrelated changes'
        if [[ -n ${AGENT_CHECKER_SKILL_NAME:-} ]]; then
            echo "::warning::checker skill checklist unavailable; using embedded fallback" >&2
        fi
    fi
}

#######################################
# common_materialize_matrix_handoff_context: Resolve compact detect handoff at execute time
#
# Description:
# Design Rules:
#   loop-detect omits large detect JSON from target_matrix; resolve from inline JSON
#   or loop-handoff artifact via LOOP_HANDOFF_DIR + HANDOFF_KEY. Write detect JSON
#   to a runner-local file and point the maker prompt at that path instead
#   of inlining JSON into PROMPT_TEXT. Rebuild verifier_context from the same JSON.
#
# Globals:
#   DETECT_RESULT_JSON - Optional inline detect JSON (read; unset in the action,
#     which resolves detect JSON from the loop-handoff artifact)
#   PROMPT_TEXT - Maker prompt (read/write)
#   STATUS_DIR - Runner-local status directory for materialized detect JSON (read)
#   DETECT_JSON_FILE - Path to materialized detect JSON when prompt uses marker (write)
#   VERIFIER_CONTEXT - Checker markdown context (read/write)
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function common_materialize_matrix_handoff_context {
    local detect_json
    local inline="${DETECT_RESULT_JSON:-"{}"}"
    local artifact_required=false

    if [[ -n ${inline} && ${inline} != "{}" ]] && ! jq -e . <<< "${inline}" > /dev/null 2>&1; then
        echo "::error::loop-execute: inline DETECT_RESULT_JSON is invalid" >&2
        return 1
    fi

    if [[ -n ${LOOP_HANDOFF_DIR:-} && -n ${HANDOFF_KEY:-} ]]; then
        if [[ -z ${inline} || ${inline} == "{}" ]]; then
            artifact_required=true
        elif ! jq -e . <<< "${inline}" > /dev/null 2>&1; then
            artifact_required=true
        fi
    fi

    detect_json="$(handoff_resolve_detect_result_json)"

    if [[ ${artifact_required} == true ]]; then
        if [[ -z ${detect_json} || ${detect_json} == "{}" ]]; then
            echo "::error::loop-execute: handoff payload missing or invalid for key ${HANDOFF_KEY}" >&2
            return 1
        fi
        if ! jq -e . <<< "${detect_json}" > /dev/null 2>&1; then
            echo "::error::loop-execute: handoff payload missing or invalid for key ${HANDOFF_KEY}" >&2
            return 1
        fi
    fi

    if [[ -z ${detect_json} || ${detect_json} == "{}" ]]; then
        return 0
    fi
    if ! jq -e . <<< "${detect_json}" > /dev/null 2>&1; then
        echo "::error::loop-execute: inline DETECT_RESULT_JSON is invalid" >&2
        return 1
    fi

    if [[ ${PROMPT_TEXT} == *"${LOOP_DETECT_RESULT_MARKER}"* ]]; then
        : "${STATUS_DIR:?}"
        DETECT_JSON_FILE="$(mktemp "${STATUS_DIR}/tmp.XXXXXX")"
        printf '%s' "${detect_json}" > "${DETECT_JSON_FILE}"
        PROMPT_TEXT="${PROMPT_TEXT//${LOOP_DETECT_RESULT_MARKER}/Structured detect JSON path: ${DETECT_JSON_FILE}}"
    fi

    if [[ -z ${VERIFIER_CONTEXT:-} ]]; then
        # The action env exports VERIFIER_CONTEXT (empty). Keep the large handoff value out of the
        # environment, or every child process fails to start (E2BIG, 128 KiB per variable).
        export -n VERIFIER_CONTEXT
        if [[ -n ${LOOP_HANDOFF_DIR:-} && -n ${HANDOFF_KEY:-} ]]; then
            VERIFIER_CONTEXT="$(handoff_read_verifier_context "${LOOP_HANDOFF_DIR}" "${HANDOFF_KEY}" || true)"
        fi
        if [[ -z ${VERIFIER_CONTEXT:-} ]]; then
            VERIFIER_CONTEXT="$(verifier_context_build_from_result "${detect_json}")"
        fi
    fi
}

#######################################
# common_parse_output_field: Extract a legacy line-oriented field from agent output
#
# Globals:
#   None
#
# Arguments:
#   $1 - Output file path
#   $2 - Field name (e.g. REASON, FILES)
#
# Outputs:
#   Field value to stdout, or empty string
#
# Returns:
#   0 on success
#
#######################################
function common_parse_output_field {
    local output_file="$1"
    local field="$2"
    grep -E "^${field}:[[:space:]]+" "${output_file}" 2> /dev/null | tail -1 | sed -E "s/^${field}:[[:space:]]*//" || true
}

#######################################
# common_render_template: Replace {{key}} placeholders in a template string
#
# Globals:
#   None
#
# Arguments:
#   $1 - Template string
#   $2.. - Alternating key/value pairs
#
# Outputs:
#   Rendered template to stdout
#
# Returns:
#   0 on success
#
#######################################
function common_render_template {
    local template="$1"
    local key value result="${template}"
    shift
    while [[ $# -gt 0 ]]; do
        key="$1"
        value="$2"
        # bash 5.2+ expands an unquoted & in the replacement to the matched text, so the value is
        # quoted; the assignment itself stays unquoted so older versions drop these quotes too.
        result=${result//\{\{${key}\}\}/"${value}"}
        shift 2
    done
    printf '%s' "${result}"
}
