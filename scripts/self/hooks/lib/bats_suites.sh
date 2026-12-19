#!/bin/bash
#######################################
# Description:
#   Shared Bats suite lookup for the Stop hooks bats_changed.sh and bats_pairing.sh.
#   Sourced library: no set -euo, main, or entry guard.
#
# Usage:
#   source "${SCRIPT_DIR}/lib/bats_suites.sh"   # from bats_changed.sh and bats_pairing.sh
#
# Design Rules:
#   - One owner for the glob-header rule: a package hook script is shared by several
#     targets, so its suite names it with a glob (for example go-hooks-*).
#######################################

#######################################
# find_hook_glob_suites: Print suites whose header names a package hook script with a glob
#
# Globals:
#   BATS_SUITE_ROOT - Directory searched for suites
#
# Arguments:
#   $1 - Repo-relative path of a changed file
#
# Outputs:
#   Suite paths to stdout, one per line; nothing for a path that is not a package hook script
#
# Returns:
#   0
#######################################
function find_hook_glob_suites {
    local path=$1 name
    [[ $path == .apm/packages/*/.apm/hooks/scripts/* && -d ${BATS_SUITE_ROOT} ]] || return 0
    name=$(printf '%s' "${path##*/}" | sed 's/[][\.*^$+?(){}|]/\\&/g')
    grep -rlE --include='*.bats' "^# Tests for \.apm/packages/[^ ]*/\.apm/hooks/scripts/${name}([[:space:]]|$)" "${BATS_SUITE_ROOT}" 2> /dev/null || true
}
