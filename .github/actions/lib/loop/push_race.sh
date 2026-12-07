#!/bin/bash
#######################################
# Description:
#   Detect a git push rejected because the remote branch moved (a push race).
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#   if push_race_is_error "${push_err}"; then ...; fi
#
# Design Rules:
#   - Functions are pure: no globals are read or written
#   - Shared by every loop state writer so one definition decides what a push race is
#
# Output:
#   None
#######################################

#######################################
# push_race_is_error: Detect a push rejected because the remote moved
#
# Globals:
#   None
#
# Arguments:
#   $1 - git push stderr text
#
# Outputs:
#   None
#
# Returns:
#   0 for "! [rejected] ... (fetch first|non-fast-forward)" without "[remote rejected]", 1 otherwise
#
#######################################
function push_race_is_error {
    local text="$1"

    if [[ ${text} == *"[remote rejected]"* ]]; then
        return 1
    fi
    [[ ${text} =~ \!\ \[rejected\].*\((fetch\ first|non-fast-forward)\) ]]
}
