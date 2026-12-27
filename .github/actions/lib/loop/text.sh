#!/bin/bash
#######################################
# Description:
#   Plain-text helpers shared by loop notify and PR body renderers.
#
# Usage:
#   loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#   text_split_csv CSV ARRAY_NAME
#   text_truncate TEXT MAX
#
# Output:
#   None (library file, sourced by other scripts)
#
# Design Rules:
#   - Pure functions: no I/O besides stdout
#   - text_split_csv is the one comma-separated list parser for loop inputs (trimmed items, empty items dropped)
#######################################

#######################################
# text_split_csv: Split a comma-separated list into a named array
#
# Globals:
#   None
#
# Arguments:
#   $1 - Comma- or newline-separated string; surrounding spaces of each item are trimmed and empty items are dropped
#   $2 - Name of the array variable that receives the items
#
# Outputs:
#   None
#
# Returns:
#   0 always
#
#######################################
function text_split_csv {
    local csv="$1"
    local -n _text_split_csv_out="$2"
    local item
    local -a raw=()

    _text_split_csv_out=()
    [[ -n ${csv} ]] || return 0
    # read stops at the first newline, which would silently drop the rest of a YAML block value.
    IFS=',' read -r -a raw <<< "${csv//$'\n'/,}"
    for item in "${raw[@]}"; do
        item="${item#"${item%%[![:space:]]*}"}"
        item="${item%"${item##*[![:space:]]}"}"
        [[ -n ${item} ]] && _text_split_csv_out+=("${item}")
    done
    return 0
}

#######################################
# text_truncate: Truncate text to max length
#
# Globals:
#   None
#
# Arguments:
#   $1 - Input text
#   $2 - Maximum length
#
# Outputs:
#   Truncated text to stdout
#
# Returns:
#   0 on success
#
#######################################
function text_truncate {
    local text="$1"
    local max="$2"
    if [[ ${#text} -le ${max} ]]; then
        printf '%s' "${text}"
    else
        printf '%s' "${text:0:max}"
    fi
}
