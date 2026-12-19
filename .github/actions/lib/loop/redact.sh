#!/bin/bash
#######################################
# Description:
#   Redact common secret patterns from loop failure and notify text.
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#   redact_sensitive_text TEXT
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - This file owns the pattern list. sanitize_log_excerpt in the ci-sweeper skill script detect_ci_failures.sh
#     is a portable copy of the function body; change the patterns here and copy the body
#     (test/bats/scripts/redact_patterns_mirror.bats fails on drift)
#######################################

#######################################
# redact_sensitive_text: Redact common secret patterns
#
# Globals:
#   None
#
# Arguments:
#   $1 - Input text
#
# Outputs:
#   Redacted text to stdout
#
# Returns:
#   0 on success
#
#######################################
function redact_sensitive_text {
    local text="$1"
    # -z reads the whole text as one record, so the PEM body can span lines
    text=$(sed -zE 's/-----BEGIN [A-Z ]+-----([^-]|-[^-])*-----END [A-Z ]+-----/[REDACTED-PEM]/g' <<< "${text}")
    text=$(sed -E 's/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/[REDACTED-JWT]/g' <<< "${text}")
    text=$(sed -E 's/x-access-token:[A-Za-z0-9._-]+/x-access-token:[REDACTED]/g' <<< "${text}")
    text=$(sed -E 's/Bearer[[:space:]]+[A-Za-z0-9._-]+/Bearer [REDACTED]/g' <<< "${text}")
    text=$(sed -E 's/Authorization:[[:space:]]*[^\"]+/Authorization: [REDACTED]/gi' <<< "${text}")
    text=$(sed -E 's/gh[pousr]_[A-Za-z0-9_]{20,}/[REDACTED]/g' <<< "${text}")
    text=$(sed -E 's/github_pat_[A-Za-z0-9_]{20,}/[REDACTED]/g' <<< "${text}")
    text=$(sed -E 's/(AKIA|ASIA)[0-9A-Z]{16}/[REDACTED]/g' <<< "${text}")
    # sk- keys (sk-ant-api03-..., sk-proj-..., sk-...); the boundary keeps words such as "risk-assessment-..." intact
    text=$(sed -E 's/(^|[^A-Za-z0-9_-])sk-[A-Za-z0-9_-]{20,}/\1[REDACTED]/g' <<< "${text}")
    text=$(sed -E 's/xox[abposr]-[A-Za-z0-9-]{10,}/[REDACTED]/g' <<< "${text}")
    text=$(sed -E 's#(https?://)[^/[:space:]:@]+:[^/[:space:]@]+@#\1[REDACTED]@#g' <<< "${text}")
    text=$(sed -E 's/(password|secret|secret[_-]?access[_-]?key|token|api[_-]?key)\"?[[:space:]]*[:=][[:space:]]*\"?[^[:space:]\"]+/\1=[REDACTED]/gi' <<< "${text}")
    printf '%s' "${text}"
}
