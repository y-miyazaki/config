#!/bin/bash
#######################################
# Description: Library loader for vscode-extensions-update-pins action scripts
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by the action's lib/*.sh entry scripts and their Bats suites)
#
# Design Rules:
# - The one place that declares what vscode-extensions-update-pins scripts load: the shared loader first, then this directory's libraries in a-z order
# - Must be idempotent (guard against multiple loading)
# - Loads nothing from another action's directory
#######################################

if [[ ${_VSCODE_EXTENSIONS_UPDATE_PINS_INIT_LOADED:-} == "true" ]]; then
    return 0
fi
_VSCODE_EXTENSIONS_UPDATE_PINS_INIT_LOADED=true

LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=../../../lib/vscode-extensions/check_registry.sh disable=SC1091
source "${LIB_DIR}/../../../lib/vscode-extensions/check_registry.sh"
# shellcheck source=./pin_versions.sh disable=SC1091
source "${LIB_DIR}/pin_versions.sh"
