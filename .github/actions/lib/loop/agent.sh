#!/bin/bash
#######################################
# Description: Agent engine invocation shared by loop actions (loop-execute, loop-agent-once)
#
# Usage: loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#
# Output:
# - None (library file, sourced by _all.sh)
#
# Design Rules:
# - agent_run maps AGENT_ENGINE to the correct CLI and token env var
# - agent_run_capture avoids pipe subshells so USAGE_* globals persist
# - Maker sessions may write; checker sessions are read-only
# - Workspace trust is never granted, so the host repository's
#   .claude/settings.json permissions.allow and additionalDirectories stay
#   unused in CI (its deny, ask, hooks and env still apply)
# - Claude permissions come only from the role's --permission-mode, the fixed
#   read-only git baseline, the caller's rules, and the fixed deny list
# - Permission rule syntax is engine-specific; engines that cannot apply the
#   supplied rules warn instead of silently dropping them
# - Token usage capture lives in usage.sh
#######################################

# Read-only git commands every claude session needs: the maker's synthesis
# prompt and the checker's diff review both run them.
CLAUDE_PLATFORM_ALLOW_RULES=(
    'Bash(git diff:*)'
    'Bash(git log:*)'
    'Bash(git show:*)'
    'Bash(git status:*)'
)

# Commands no claude session may run: GitHub writes, push, outbound transfer,
# environment dumps, privilege escalation, and git diff/log/show --output file
# writes.
CLAUDE_PLATFORM_DENY_RULES=(
    'Bash(curl:*)'
    'Bash(env:*)'
    'Bash(gh api *--method*)'
    'Bash(gh api *-X DELETE*)'
    'Bash(gh api *-X PATCH*)'
    'Bash(gh api *-X POST*)'
    'Bash(gh api *-X PUT*)'
    'Bash(gh api *-X delete*)'
    'Bash(gh api *-X patch*)'
    'Bash(gh api *-X post*)'
    'Bash(gh api *-X put*)'
    'Bash(gh api *-XDELETE*)'
    'Bash(gh api *-XPATCH*)'
    'Bash(gh api *-XPOST*)'
    'Bash(gh api *-XPUT*)'
    'Bash(gh issue close:*)'
    'Bash(gh issue comment:*)'
    'Bash(gh issue create:*)'
    'Bash(gh issue delete:*)'
    'Bash(gh issue edit:*)'
    'Bash(gh label create:*)'
    'Bash(gh label delete:*)'
    'Bash(gh label edit:*)'
    'Bash(gh pr close:*)'
    'Bash(gh pr comment:*)'
    'Bash(gh pr create:*)'
    'Bash(gh pr edit:*)'
    'Bash(gh pr merge:*)'
    'Bash(gh pr review:*)'
    'Bash(gh release create:*)'
    'Bash(gh release delete:*)'
    'Bash(gh release edit:*)'
    'Bash(gh release upload:*)'
    'Bash(gh run cancel:*)'
    'Bash(gh run rerun:*)'
    'Bash(gh secret:*)'
    'Bash(gh variable:*)'
    'Bash(gh workflow run:*)'
    'Bash(git diff *--output*)'
    'Bash(git log *--output*)'
    'Bash(git push:*)'
    'Bash(git show *--output*)'
    'Bash(printenv:*)'
    'Bash(sudo:*)'
    'Bash(wget:*)'
)

#######################################
# agent_append_claude_permission_args: Add permission flags for a Claude print session
#
# Description:
#   A print-mode session has no approver, and workspace trust is never granted,
#   so the permission surface is exactly these four parts:
#   - --setting-sources project loads the host repository's project settings
#     (deny/ask rules, hooks, env, .mcp.json); its allow rules stay inactive
#     without workspace trust.
#   - --permission-mode follows the role: acceptEdits for makers (Edit/Write
#     allowed, commands still need a rule) and dontAsk for checkers (every call
#     without an allow rule is denied).
#   - --allowedTools carries CLAUDE_PLATFORM_ALLOW_RULES followed by the rules
#     the calling workflow declared in AGENT_TOOL_ALLOWLIST.
#   - --disallowedTools carries CLAUDE_PLATFORM_DENY_RULES followed by the rules
#     the calling workflow declared in AGENT_TOOL_DENYLIST; deny rules outrank
#     every allow rule.
#
# Globals:
#   AGENT_TOOL_ALLOWLIST - Optional newline-separated permission rules (may be unset)
#   AGENT_TOOL_DENYLIST - Optional newline-separated deny rules (may be unset)
#   CLAUDE_PLATFORM_ALLOW_RULES - Fixed read-only allow baseline (read)
#   CLAUDE_PLATFORM_DENY_RULES - Fixed deny list (read)
#
# Arguments:
#   $1 - Name of the ARGS array variable (nameref)
#   $2 - allow_writes flag (true|false). Checker uses false.
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function agent_append_claude_permission_args {
    local -n args_ref=$1
    local allow_writes="${2:-true}"
    local -a allow_rules=("${CLAUDE_PLATFORM_ALLOW_RULES[@]}")
    local -a deny_rules=("${CLAUDE_PLATFORM_DENY_RULES[@]}")
    local rule

    args_ref+=(--setting-sources project)
    if [[ ${allow_writes} == "true" ]]; then
        args_ref+=(--permission-mode acceptEdits)
    else
        args_ref+=(--permission-mode dontAsk)
    fi
    if [[ -n ${AGENT_TOOL_ALLOWLIST:-} ]]; then
        while IFS= read -r rule; do
            [[ -n ${rule} ]] && allow_rules+=("${rule}")
        done <<< "${AGENT_TOOL_ALLOWLIST}"
    fi
    if [[ -n ${AGENT_TOOL_DENYLIST:-} ]]; then
        while IFS= read -r rule; do
            [[ -n ${rule} ]] && deny_rules+=("${rule}")
        done <<< "${AGENT_TOOL_DENYLIST}"
    fi
    args_ref+=(--allowedTools "${allow_rules[@]}")
    args_ref+=(--disallowedTools "${deny_rules[@]}")
}

#######################################
# agent_run: Execute the configured AI engine CLI
#
# Globals:
#   AGENT_TOOL_ALLOWLIST - Optional newline-separated extra tool rules (claude only)
#   AGENT_TOOL_DENYLIST - Optional newline-separated extra deny rules (claude only)
#   AGENT_TOKEN - Authentication token for the selected engine
#   ATTEMPT - Optional loop attempt number recorded on the usage session
#   DETECT_JSON_FILE - Optional materialized detect JSON path granted as an extra read directory
#   EFFORT - Optional reasoning effort level (engines with a dedicated flag only)
#   AGENT_ENGINE - Engine name (claude|copilot|codex|cursor)
#   LOOP_MESSAGE_DIR - Optional directory the agent writes message files into, granted as an extra directory (claude only)
#   MAX_BUDGET_USD - Optional spend cap for the session in USD (claude only)
#   MAX_TURNS - Optional max turns override
#   MODEL - Optional model override
#   PROMPT - Prompt text
#   USAGE_ROLE - Session role recorded in the usage breakdown (default: agent)
#   WORKING_DIRECTORY - Working directory for write-capable engines
#
# Arguments:
#   $1 - allow_writes flag (true|false). Checker uses false.
#
# Outputs:
#   None
#
# Returns:
#   Engine CLI exit code
#
#######################################
function agent_run {
    local allow_writes="${1:-true}"
    local working_root="${WORKING_DIRECTORY:-.}"
    local rc=0

    mcp_prepare_agent "${AGENT_ENGINE:-}" "${working_root}"
    agent_warn_unsupported_allowed_tools "${AGENT_ENGINE:-}"
    agent_warn_unsupported_budget "${AGENT_ENGINE:-}"
    agent_warn_unsupported_effort "${AGENT_ENGINE:-}"

    # Opened here rather than in agent_run_capture: loop-agent-once calls
    # agent_run directly when it has no output file, and that session must be
    # measured too.
    usage_session_begin "${USAGE_ROLE:-agent}" "${ATTEMPT:-}"
    agent_run_engine "${allow_writes}" || rc=$?
    usage_session_end
    return "${rc}"
}

#######################################
# agent_run_capture: Run agent and capture output without a pipe subshell
#
# Description:
#   Writes stdout/stderr to output_file, mirrors the same content to stdout for
#   CI logs, and returns the agent exit code. Avoids `cmd | tee` so USAGE_*
#   globals updated inside agent_run remain visible to the caller.
#
# Globals:
#   USAGE_* - Preserved from agent_run / usage_run_cursor_agent
#
# Arguments:
#   $1 - Output file path
#   $2 - allow_writes flag (true|false), forwarded to agent_run
#
# Outputs:
#   None
#
# Returns:
#   Engine CLI exit code
#
#######################################
function agent_run_capture {
    local output_file="${1:?output_file required}"
    local allow_writes="${2:-true}"
    local rc=0

    agent_run "${allow_writes}" > "${output_file}" 2>&1 || rc=$?
    cat "${output_file}"
    return "${rc}"
}

#######################################
# agent_run_engine: Dispatch one session to the configured engine CLI
#
# Globals:
#   Same as agent_run
#
# Arguments:
#   $1 - allow_writes flag (true|false). Checker uses false.
#
# Outputs:
#   None
#
# Returns:
#   Engine CLI exit code
#
#######################################
function agent_run_engine {
    local allow_writes="${1:-true}"
    local session_prompt="${PROMPT:-}"

    case "${AGENT_ENGINE:-}" in
        claude)
            export ANTHROPIC_API_KEY="${AGENT_TOKEN}"
            # --setting-sources project also loads the host repository's Stop hooks; a review
            # gate there makes the session end on a review hand-back, not the report the
            # output contract requires.
            export REVIEW_GATE_DISABLED=1
            # stream-json (not --bare) so usage.sh can read the usage event;
            # the wrapper restores the final text on stdout for report parsing.
            local -a ARGS=(-p "${session_prompt}" --output-format stream-json --verbose)
            mcp_append_agent_args ARGS "${AGENT_ENGINE:-}"
            agent_append_claude_permission_args ARGS "${allow_writes}"
            # Detect JSON lives in STATUS_DIR, outside the worktree; without this the
            # agent cannot read the path the prompt points at.
            if [[ -n ${DETECT_JSON_FILE:-} ]]; then ARGS+=(--add-dir "$(dirname "${DETECT_JSON_FILE}")"); fi
            if [[ -n ${LOOP_MESSAGE_DIR:-} ]]; then ARGS+=(--add-dir "${LOOP_MESSAGE_DIR}"); fi
            # The checker prompt points at the verifier skill's output contract, which lives in
            # the trusted checkout, outside the checker worktree; dontAsk denies the Read otherwise.
            if [[ ${allow_writes} != "true" && -n ${VERIFIER_SKILL_ROOT:-} ]]; then ARGS+=(--add-dir "${VERIFIER_SKILL_ROOT}"); fi
            if [[ -n ${EFFORT:-} ]]; then ARGS+=(--effort "${EFFORT}"); fi
            if [[ -n ${MAX_BUDGET_USD:-} ]]; then ARGS+=(--max-budget-usd "${MAX_BUDGET_USD}"); fi
            if [[ -n ${MAX_TURNS:-} ]]; then ARGS+=(--max-turns "${MAX_TURNS}"); fi
            if [[ -n ${MODEL:-} ]]; then ARGS+=(--model "${MODEL}"); fi
            usage_run_claude_agent "${ARGS[@]}"
            ;;
        copilot)
            export COPILOT_GITHUB_TOKEN="${AGENT_TOKEN}"
            local -a ARGS=(-p "${session_prompt}" --no-ask-user)
            mcp_append_agent_args ARGS "${AGENT_ENGINE:-}"
            if [[ -n ${MAX_TURNS:-} ]]; then ARGS+=(--max-turns "${MAX_TURNS}"); fi
            if [[ -n ${MODEL:-} ]]; then ARGS+=(--model "${MODEL}"); fi
            copilot "${ARGS[@]}"
            ;;
        codex)
            export OPENAI_API_KEY="${AGENT_TOKEN}"
            local -a ARGS=(--prompt "${session_prompt}" --auto-approve)
            mcp_append_agent_args ARGS "${AGENT_ENGINE:-}"
            if [[ -n ${MODEL:-} ]]; then ARGS+=(--model "${MODEL}"); fi
            codex "${ARGS[@]}"
            ;;
        cursor)
            export CURSOR_API_KEY="${AGENT_TOKEN}"
            local -a ARGS=(-p "${session_prompt}" --print --output-format stream-json --trust)
            mcp_append_agent_args ARGS "${AGENT_ENGINE:-}"
            local agent_bin
            if [[ ${allow_writes} == "true" && ${WORKING_DIRECTORY} != "." ]]; then
                ARGS+=(--force)
            fi
            if [[ -n ${MODEL:-} ]]; then ARGS+=(--model "${MODEL}"); fi
            if command -v agent > /dev/null 2>&1; then
                agent_bin="agent"
            elif command -v cursor-agent > /dev/null 2>&1; then
                agent_bin="cursor-agent"
            else
                echo "::error::Cursor CLI (agent) not found in PATH"
                exit 1
            fi
            usage_run_cursor_agent "${agent_bin}" "${ARGS[@]}"
            ;;
        *)
            echo "::error::Unsupported engine: ${AGENT_ENGINE:-}"
            exit 1
            ;;
    esac
}

#######################################
# agent_warn_unsupported_allowed_tools: Report rules the selected engine cannot apply
#
# Description:
#   Permission rule syntax is engine-specific and does not translate: claude
#   scopes a command to any depth, copilot's shell() stops at the first
#   subcommand, cursor reads its own .cursor/cli.json, and codex has no per-tool
#   allowlist at all. Rather than mistranslate, non-claude engines surface the
#   unused rules so the caller moves them to that engine's own config.
#
# Globals:
#   AGENT_TOOL_ALLOWLIST - Optional newline-separated permission rules (read)
#
# Arguments:
#   $1 - Engine name
#
# Outputs:
#   Workflow warning when rules are set for an engine that ignores them
#
# Returns:
#   0 always
#
#######################################
function agent_warn_unsupported_allowed_tools {
    local engine_name="${1:?engine name required}"

    [[ -z ${AGENT_TOOL_ALLOWLIST:-} ]] && return 0
    case "${engine_name}" in
        claude) return 0 ;;
        *)
            echo "::warning::engine=${engine_name} ignores agent_tool_allowlist;" \
                "declare its permissions in the engine's own config" \
                "(copilot: --allow-tool, cursor: .cursor/cli.json, codex: sandbox/approval policy)"
            ;;
    esac
    return 0
}

#######################################
# agent_warn_unsupported_budget: Report MAX_BUDGET_USD when the engine has no spend cap
#
# Globals:
#   MAX_BUDGET_USD - Optional spend cap in USD (read)
#
# Arguments:
#   $1 - Engine name
#
# Outputs:
#   Workflow warning when MAX_BUDGET_USD is set for an engine that ignores it
#
# Returns:
#   0 always
#
#######################################
function agent_warn_unsupported_budget {
    local engine_name="${1:?engine name required}"

    if [[ -n ${MAX_BUDGET_USD:-} && ${engine_name} != "claude" ]]; then
        echo "::warning::engine=${engine_name} has no spend cap; max_budget_usd='${MAX_BUDGET_USD}' is not enforced"
    fi
    return 0
}

#######################################
# agent_warn_unsupported_effort: Report EFFORT when the engine has no effort flag
#
# Description:
#   Only engines exposing a dedicated effort flag consume EFFORT. Engines that
#   encode effort in the model ID (for example cursor's `-low` suffix) must set
#   it there instead, so a stray EFFORT is surfaced rather than silently dropped.
#
# Globals:
#   EFFORT - Optional reasoning effort level (read)
#
# Arguments:
#   $1 - Engine name
#
# Outputs:
#   Workflow warning when EFFORT is set for an engine that ignores it
#
# Returns:
#   0 always
#
#######################################
function agent_warn_unsupported_effort {
    local engine_name="${1:?engine name required}"

    [[ -z ${EFFORT:-} ]] && return 0
    case "${engine_name}" in
        claude) return 0 ;;
        *)
            echo "::warning::engine=${engine_name} ignores effort='${EFFORT}'; encode the effort level in the model ID instead"
            ;;
    esac
    return 0
}
