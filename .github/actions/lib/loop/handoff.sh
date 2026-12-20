#!/bin/bash
#######################################
# Description: Artifact-oriented job handoff for loop detect → execute
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#
# Output:
# - None (library file; writes bundle files under a handoff directory)
#
# Design Rules:
# - Large per-target payloads live under payloads/<sanitized-key>.json
# - target_matrix job output carries handoff_key only (no inlined result)
# - Execute/finalize jobs download the artifact and resolve by handoff_key
#######################################

#######################################
# Global variables
#######################################
LOOP_HANDOFF_VERSION=1
# The maker prompt carries this marker instead of the detect JSON; loop-execute replaces it with a runner-local file path
# (common_materialize_matrix_handoff_context). The one definition for every producer and for the consumer.
LOOP_DETECT_RESULT_MARKER='__LOOP_DETECT_RESULT_JSON__'

#######################################
# handoff_emit_result_section: Print the "Change Detection Result" prompt section with the marker
#
# Description:
#   Keeps the detect JSON out of the prompt, so the prompt (and the target_matrix job output that carries
#   it) stays small however many comments or files the detect result holds. The JSON itself travels in
#   the handoff artifact.
#
# Globals:
#   LOOP_DETECT_RESULT_MARKER - Marker line (read)
#
# Arguments:
#   None
#
# Outputs:
#   STDOUT: the section heading, the marker and a one-line explanation
#
# Returns:
#   0 always
#
#######################################
function handoff_emit_result_section {
    echo "## Change Detection Result"
    echo "${LOOP_DETECT_RESULT_MARKER}"
    echo "At execute time this is replaced with a runner-local JSON file path (not inlined JSON)."
}

#######################################
# handoff_init_bundle: Create an empty handoff bundle directory
#
# Globals:
#   None
#
# Arguments:
#   $1 - Handoff bundle directory
#
# Outputs:
#   Echoes handoff directory on stdout
#
# Returns:
#   0 on success
#
#######################################
function handoff_init_bundle {
    local handoff_dir="$1"

    if [[ -z ${handoff_dir} ]]; then
        echo "::error::loop-handoff: handoff_dir is required" >&2
        return 1
    fi
    if [[ ${handoff_dir} != /* ]]; then
        echo "::error::loop-handoff: handoff_dir must be an absolute path" >&2
        return 1
    fi
    if [[ ${handoff_dir} == "/" ]]; then
        echo "::error::loop-handoff: handoff_dir must not be filesystem root" >&2
        return 1
    fi

    rm -rf "${handoff_dir}"
    mkdir -p "${handoff_dir}/payloads"
    printf '%s' "${handoff_dir}"
}

#######################################
# handoff_payload_path: Resolve payload file path for a target key
#
# Globals:
#   None
#
# Arguments:
#   $1 - Handoff bundle directory
#   $2 - Handoff key
#
# Outputs:
#   Absolute or relative payload path on stdout
#
# Returns:
#   0 on success
#
#######################################
function handoff_payload_path {
    local handoff_dir="$1"
    local handoff_key="$2"
    printf '%s/payloads/%s.json' "${handoff_dir}" "$(handoff_sanitize_key "${handoff_key}")"
}

#######################################
# handoff_read_detect_result: Read detect result JSON from a payload
#
# Globals:
#   None
#
# Arguments:
#   $1 - Handoff bundle directory
#   $2 - Handoff key
#
# Outputs:
#   Detect result JSON to stdout; non-zero when payload is missing
#
# Returns:
#   0 on success
#
#######################################
function handoff_read_detect_result {
    local handoff_dir="$1"
    local handoff_key="$2"
    local payload

    payload="$(handoff_read_payload "${handoff_dir}" "${handoff_key}")" || return 1
    jq -c '.result // {}' <<< "${payload}"
}

#######################################
# handoff_read_payload: Read raw payload JSON for a target key
#
# Globals:
#   None
#
# Arguments:
#   $1 - Handoff bundle directory
#   $2 - Handoff key
#
# Outputs:
#   Payload JSON to stdout; non-zero when missing or invalid
#
# Returns:
#   0 on success
#
#######################################
function handoff_read_payload {
    local handoff_dir="$1"
    local handoff_key="$2"
    local payload_file

    payload_file="$(handoff_payload_path "${handoff_dir}" "${handoff_key}")"
    if [[ ! -f ${payload_file} ]]; then
        return 1
    fi
    if ! jq -e . "${payload_file}" > /dev/null 2>&1; then
        return 1
    fi
    cat "${payload_file}"
}

#######################################
# handoff_read_verifier_context: Read checker markdown from a payload
#
# Globals:
#   None
#
# Arguments:
#   $1 - Handoff bundle directory
#   $2 - Handoff key
#
# Outputs:
#   Checker context markdown on stdout (may be empty)
#
# Returns:
#   0 on success
#
#######################################
function handoff_read_verifier_context {
    local handoff_dir="$1"
    local handoff_key="$2"
    local payload

    payload="$(handoff_read_payload "${handoff_dir}" "${handoff_key}")" || return 1
    jq -r '.verifier_context // ""' <<< "${payload}"
}

#######################################
# handoff_resolve_detect_result_json: Resolve detect JSON from env
#
# Globals:
#   DETECT_RESULT_JSON - Inline detect JSON from workflow input (read)
#   HANDOFF_KEY - Handoff key for artifact payload lookup (read)
#   LOOP_HANDOFF_DIR - Downloaded handoff bundle directory (read)
#
# Arguments:
#   None
#
# Outputs:
#   Detect result JSON on stdout
#
# Returns:
#   0 on success
#
#######################################
function handoff_resolve_detect_result_json {
    local inline="${DETECT_RESULT_JSON:-"{}"}"

    if [[ -n ${inline} && ${inline} != "{}" ]] && jq -e . <<< "${inline}" > /dev/null 2>&1; then
        printf '%s' "${inline}"
        return 0
    fi

    if [[ -n ${LOOP_HANDOFF_DIR:-} && -n ${HANDOFF_KEY:-} ]]; then
        handoff_read_detect_result "${LOOP_HANDOFF_DIR}" "${HANDOFF_KEY}" && return 0
    fi

    printf '%s' '{}'
}

#######################################
# handoff_sanitize_key: Map target key to a safe filename stem
#
# Globals:
#   None
#
# Arguments:
#   $1 - Handoff key (e.g. integration:main)
#
# Outputs:
#   Sanitized stem on stdout
#
# Returns:
#   0 on success
#
#######################################
function handoff_sanitize_key {
    local handoff_key="$1"
    printf '%s' "${handoff_key}" | base64 -w0 | tr '+/' '-_' | tr -d '='
}

#######################################
# handoff_write_bundle: Write manifest and payloads for all candidates
#
# Globals:
#   LOOP_HANDOFF_VERSION - Manifest schema version (read)
#
# Arguments:
#   $1 - Handoff bundle directory
#   $2.. - Full candidate JSON object strings
#
# Outputs:
#   None
#
# Returns:
#   0 on success
#
#######################################
function handoff_write_bundle {
    local handoff_dir="$1"
    shift
    local -a candidates=("$@")
    local candidate handoff_key
    local -a keys=()

    handoff_init_bundle "${handoff_dir}" > /dev/null

    for candidate in "${candidates[@]}"; do
        [[ -z ${candidate} ]] && continue
        handoff_key="$(jq -r '.target_json.key // empty' <<< "${candidate}")"
        [[ -z ${handoff_key} ]] && continue
        if ! handoff_write_candidate_payload "${handoff_dir}" "${candidate}"; then
            echo "::error::loop-handoff: failed to write payload for ${handoff_key}" >&2
            return 1
        fi
        keys+=("${handoff_key}")
    done

    printf '%s\n' "${keys[@]}" | jq -Rs --argjson version "${LOOP_HANDOFF_VERSION}" '
        split("\n")
        | map(select(length > 0))
        | {version: $version, keys: .}
    ' > "${handoff_dir}/manifest.json"
}

#######################################
# handoff_write_candidate_payload: Write one candidate payload file
#
# Globals:
#   None
#
# Arguments:
#   $1 - Handoff bundle directory
#   $2 - Full candidate JSON object string
#
# Outputs:
#   None
#
# Returns:
#   0 on success, non-zero on invalid candidate
#
#######################################
function handoff_write_candidate_payload {
    local handoff_dir="$1"
    local candidate="$2"
    local handoff_key payload_file result_file jq_stderr verifier_file

    if ! jq -e . <<< "${candidate}" > /dev/null 2>&1; then
        return 1
    fi

    handoff_key="$(jq -r '.target_json.key // empty' <<< "${candidate}")"
    if [[ -z ${handoff_key} ]]; then
        return 1
    fi

    payload_file="$(handoff_payload_path "${handoff_dir}" "${handoff_key}")"
    result_file="$(mktemp)"
    jq_stderr="$(mktemp)"
    jq -c '.result // {}' <<< "${candidate}" > "${result_file}"
    verifier_file="$(mktemp)"
    jq -rj '.verifier_context // ""' <<< "${candidate}" > "${verifier_file}"

    jq -n \
        --arg handoff_key "${handoff_key}" \
        --rawfile verifier_context "${verifier_file}" \
        --slurpfile result "${result_file}" \
        '{handoff_key: $handoff_key, result: $result[0], verifier_context: $verifier_context}' \
        > "${payload_file}" 2> "${jq_stderr}" || {
            rm -f "${result_file}" "${jq_stderr}" "${verifier_file}"
            return 1
        }

    rm -f "${result_file}" "${jq_stderr}" "${verifier_file}"
    return 0
}
