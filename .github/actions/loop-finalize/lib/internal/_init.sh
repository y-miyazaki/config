#!/bin/bash
#######################################
# Description: Library loader for loop-finalize action scripts
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by the action's lib/*.sh entry scripts and their Bats suites)
#
# Design Rules:
# - The one place that declares what loop-finalize scripts load: the shared loader first, then this directory's libraries in a-z order
# - Must be idempotent (guard against multiple loading)
# - Loads nothing from another action's directory
#######################################

if [[ ${_LOOP_FINALIZE_INIT_LOADED:-} == "true" ]]; then
    return 0
fi
_LOOP_FINALIZE_INIT_LOADED=true

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=../../../lib/loop/_all.sh disable=SC1091
source "${LIB_DIR}/../../../lib/loop/_all.sh"
# shellcheck source=./deliver_issue_create.sh disable=SC1091
source "${LIB_DIR}/deliver_issue_create.sh"
# shellcheck source=./deliver_message.sh disable=SC1091
source "${LIB_DIR}/deliver_message.sh"
# shellcheck source=./ensure_labels.sh disable=SC1091
source "${LIB_DIR}/ensure_labels.sh"
# shellcheck source=./prune_targets.sh disable=SC1091
source "${LIB_DIR}/prune_targets.sh"
