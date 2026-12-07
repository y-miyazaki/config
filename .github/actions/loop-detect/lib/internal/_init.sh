#!/bin/bash
#######################################
# Description: Library loader for loop-detect action scripts
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by the action's lib/*.sh entry scripts and their Bats suites)
#
# Design Rules:
# - The one place that declares what loop-detect scripts load: the shared loader first, then this directory's libraries in a-z order
# - Must be idempotent (guard against multiple loading)
# - Loads nothing from another action's directory
#######################################

if [[ ${_LOOP_DETECT_INIT_LOADED:-} == "true" ]]; then
    return 0
fi
_LOOP_DETECT_INIT_LOADED=true

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=../../../lib/loop/_all.sh disable=SC1091
source "${LIB_DIR}/../../../lib/loop/_all.sh"
# shellcheck source=./branches.sh disable=SC1091
source "${LIB_DIR}/branches.sh"
# shellcheck source=./defaults.sh disable=SC1091
source "${LIB_DIR}/defaults.sh"
# shellcheck source=./items.sh disable=SC1091
source "${LIB_DIR}/items.sh"
# shellcheck source=./matrix.sh disable=SC1091
source "${LIB_DIR}/matrix.sh"
# shellcheck source=./prs.sh disable=SC1091
source "${LIB_DIR}/prs.sh"
# shellcheck source=./range_detect.sh disable=SC1091
source "${LIB_DIR}/range_detect.sh"
# shellcheck source=./state.sh disable=SC1091
source "${LIB_DIR}/state.sh"
