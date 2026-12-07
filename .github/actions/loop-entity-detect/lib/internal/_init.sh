#!/bin/bash
#######################################
# Description: Library loader for loop-entity-detect action scripts
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by the action's lib/*.sh entry scripts and their Bats suites)
#
# Design Rules:
# - The one place that declares what loop-entity-detect scripts load: the shared loader first, then this directory's libraries in a-z order
# - Must be idempotent (guard against multiple loading)
# - Loads nothing from another action's directory
#######################################

if [[ ${_LOOP_ENTITY_DETECT_INIT_LOADED:-} == "true" ]]; then
    return 0
fi
_LOOP_ENTITY_DETECT_INIT_LOADED=true

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=../../../lib/loop/_all.sh disable=SC1091
source "${LIB_DIR}/../../../lib/loop/_all.sh"
# shellcheck source=./entity_target.sh disable=SC1091
source "${LIB_DIR}/entity_target.sh"
# shellcheck source=./outputs.sh disable=SC1091
source "${LIB_DIR}/outputs.sh"
