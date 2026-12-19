#!/bin/bash
#######################################
# Description: Library loader for loop-execute action scripts
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by the action's lib/*.sh entry scripts and their Bats suites)
#
# Design Rules:
# - The one place that declares what loop-execute scripts load: the shared loader first, then this directory's libraries in a-z order
# - Must be idempotent (guard against multiple loading)
# - Loads nothing from another action's directory
#######################################

if [[ ${_LOOP_EXECUTE_INIT_LOADED:-} == "true" ]]; then
    return 0
fi
_LOOP_EXECUTE_INIT_LOADED=true

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=../../../lib/loop/_all.sh disable=SC1091
source "${LIB_DIR}/../../../lib/loop/_all.sh"
# shellcheck source=./check_agent_report.sh disable=SC1091
source "${LIB_DIR}/check_agent_report.sh"
# shellcheck source=./checker_tree.sh disable=SC1091
source "${LIB_DIR}/checker_tree.sh"
# shellcheck source=./common.sh disable=SC1091
source "${LIB_DIR}/common.sh"
# shellcheck source=./maker.sh disable=SC1091
source "${LIB_DIR}/maker.sh"
# shellcheck source=./paths.sh disable=SC1091
source "${LIB_DIR}/paths.sh"
# shellcheck source=./rejections.sh disable=SC1091
source "${LIB_DIR}/rejections.sh"
# shellcheck source=./verifier.sh disable=SC1091
source "${LIB_DIR}/verifier.sh"
# shellcheck source=./verifier_skill.sh disable=SC1091
source "${LIB_DIR}/verifier_skill.sh"
