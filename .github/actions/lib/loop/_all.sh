#!/bin/bash
# shellcheck disable=SC1091
#######################################
# Description: All-in-one loader for the shared loop libraries (.github/actions/lib/loop)
#
# Usage:
#   (<action>/lib/internal/_init.sh) source "${LIB_DIR}/../../../lib/loop/_all.sh"
#   (composite action.yml run: steps) source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh"
#
# Output:
# - None (library file, sourced by action scripts)
#
# Design Rules:
# - The one place that declares which shared libraries exist; a consumer sources this file only
# - Must be idempotent (guard against multiple loading)
# - Libraries are sourced in a-z order so a missing one is easy to spot; a library that needs a sibling at load time sources it itself
# - Paths come from BASH_SOURCE, so the pinned action checkout is always the source (never the cwd or a target tree)
# - Executable entry points (export_failure_diag.sh) are not loaded here
# - A new shared library is added here in the change that adds it
#######################################

if [[ ${_LOOP_LIB_ALL_LOADED:-} == "true" ]]; then
    return 0
fi
_LOOP_LIB_ALL_LOADED=true

LOOP_ACTION_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=./admission.sh
source "${LOOP_ACTION_LIB_DIR}/admission.sh"
# shellcheck source=./agent.sh
source "${LOOP_ACTION_LIB_DIR}/agent.sh"
# shellcheck source=./build_constraints.sh
source "${LOOP_ACTION_LIB_DIR}/build_constraints.sh"
# shellcheck source=./check_loop_write_contract.sh
source "${LOOP_ACTION_LIB_DIR}/check_loop_write_contract.sh"
# shellcheck source=./check_names.sh
source "${LOOP_ACTION_LIB_DIR}/check_names.sh"
# shellcheck source=./created_by.sh
source "${LOOP_ACTION_LIB_DIR}/created_by.sh"
# shellcheck source=./delivery.sh
source "${LOOP_ACTION_LIB_DIR}/delivery.sh"
# shellcheck source=./detect_env.sh
source "${LOOP_ACTION_LIB_DIR}/detect_env.sh"
# shellcheck source=./edit_paths.sh
source "${LOOP_ACTION_LIB_DIR}/edit_paths.sh"
# shellcheck source=./failure_record.sh
source "${LOOP_ACTION_LIB_DIR}/failure_record.sh"
# shellcheck source=./git_auth.sh
source "${LOOP_ACTION_LIB_DIR}/git_auth.sh"
# shellcheck source=./handoff.sh
source "${LOOP_ACTION_LIB_DIR}/handoff.sh"
# shellcheck source=./loop_message.sh
source "${LOOP_ACTION_LIB_DIR}/loop_message.sh"
# shellcheck source=./loop_meta.sh
source "${LOOP_ACTION_LIB_DIR}/loop_meta.sh"
# shellcheck source=./mcp.sh
source "${LOOP_ACTION_LIB_DIR}/mcp.sh"
# shellcheck source=./outcome.sh
source "${LOOP_ACTION_LIB_DIR}/outcome.sh"
# shellcheck source=./push_race.sh
source "${LOOP_ACTION_LIB_DIR}/push_race.sh"
# shellcheck source=./redact.sh
source "${LOOP_ACTION_LIB_DIR}/redact.sh"
# shellcheck source=./resolve_state_file.sh
source "${LOOP_ACTION_LIB_DIR}/resolve_state_file.sh"
# shellcheck source=./retention.sh
source "${LOOP_ACTION_LIB_DIR}/retention.sh"
# shellcheck source=./state_pr.sh
source "${LOOP_ACTION_LIB_DIR}/state_pr.sh"
# shellcheck source=./state_snapshot.sh
source "${LOOP_ACTION_LIB_DIR}/state_snapshot.sh"
# shellcheck source=./target_tree.sh
source "${LOOP_ACTION_LIB_DIR}/target_tree.sh"
# shellcheck source=./text.sh
source "${LOOP_ACTION_LIB_DIR}/text.sh"
# shellcheck source=./usage.sh
source "${LOOP_ACTION_LIB_DIR}/usage.sh"
# shellcheck source=./verifier_context.sh
source "${LOOP_ACTION_LIB_DIR}/verifier_context.sh"
