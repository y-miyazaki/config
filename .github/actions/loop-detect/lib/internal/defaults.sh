#!/bin/bash
#######################################
# Description: Global defaults and run-scoped state for loop-detect
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#
# Output:
# - None (library file, sourced by _init.sh)
#
# Design Rules:
# - Variable definitions only; no functions and no side effects beyond assignment
# - Arrays use declare -g so they stay global when the loader is sourced from a function (Bats setup)
#######################################

# Plumbing defaults only; decision inputs (DELIVERY, LEVEL) and the level-keyed
# AGENT_* inputs have no default and are validated in detect.sh.
DETECT_BRANCH_MATCH_MODE="${DETECT_BRANCH_MATCH_MODE:-glob}"
DETECT_ITEMS="${DETECT_ITEMS:-false}"
DETECT_MAX_TARGETS="${DETECT_MAX_TARGETS:-3}"
DETECT_PRIORITY="${DETECT_PRIORITY:-integration,pull_request}"
DETECT_PR_DENYLIST="${DETECT_PR_DENYLIST:-draft,label:no-loop}"
FINALIZE_COMMIT_PATHS="${FINALIZE_COMMIT_PATHS:-}"
DETECT_PR_BOT_ALLOWLIST="${DETECT_PR_BOT_ALLOWLIST:-}"
DETECT_PR_ENABLED="${DETECT_PR_ENABLED:-false}"
LOOP_SCOPED_HEAD_BRANCH="${LOOP_SCOPED_HEAD_BRANCH:-}"
DETECT_PR_NUMBER="${DETECT_PR_NUMBER:-}"
DETECT_BRANCH_MATCH="${DETECT_BRANCH_MATCH:-}"
AGENT_EDIT_ALLOWLIST="${AGENT_EDIT_ALLOWLIST:-}"
AGENT_EDIT_DENYLIST="${AGENT_EDIT_DENYLIST:-}"
AGENT_EDIT_TARGET="${AGENT_EDIT_TARGET:-}"
AGENT_UNCHANGED_VERDICT="${AGENT_UNCHANGED_VERDICT:-}"
AGENT_MAKER_INSTRUCTIONS="${AGENT_MAKER_INSTRUCTIONS:-}"
BUDGET_MAX_RUNS_PER_DAY="${BUDGET_MAX_RUNS_PER_DAY:-}"
BUDGET_MAX_TOKENS_PER_DAY="${BUDGET_MAX_TOKENS_PER_DAY:-}"
DELIVERY="${DELIVERY:-}"
LEVEL="${LEVEL:-}"

# Populated by detect.sh and sourced libraries.
# shellcheck disable=SC2034
declare -ga CANDIDATES_JSON=()
# shellcheck disable=SC2034
declare -ga INTEGRATION_BRANCHES=()
# shellcheck disable=SC2034
declare -ga OPEN_PRS_JSON=()
# shellcheck disable=SC2034
CIRCUIT_BREAKER_BLOCKED=0
# shellcheck disable=SC2034
PENDING_PR_BLOCKED=0
# shellcheck disable=SC2034
GATE_BLOCKED=0
# shellcheck disable=SC2034
TARGET_PENDING_PR_STATE="none"
# shellcheck disable=SC2034
TARGET_STATE_JSON="{}"
# shellcheck disable=SC2034
GATE_BLOCK_REASON=""
# shellcheck disable=SC2034
SKIP_DETAIL=""
# Separate worktree that holds the checked-out target (set by checkout_context); the trusted checkout never switches.
# shellcheck disable=SC2034
TARGET_TREE_DIR=""
# Repo-relative state paths written into the target tree from the state branch before the detect script runs.
# shellcheck disable=SC2034
TARGET_STATE_PATHS=()
# Commit checked out in the target tree (set by checkout_context; empty before the first checkout or after a failure).
# shellcheck disable=SC2034
TARGET_COMMIT=""
