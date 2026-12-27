#!/bin/bash
#######################################
# Description: MCP enablement helpers for loop agent CLIs
#
# Usage: loaded through _all.sh: source "${LIB_DIR}/../../../lib/loop/_all.sh" in <action>/lib/internal/_init.sh, or source "${GITHUB_ACTION_PATH}/../lib/loop/_all.sh" in action.yml
#
# Output:
# - None (library file, sourced by other scripts)
#
# Design Rules:
# - mcp_resolve_json_path prefers .mcp.json, then .cursor/mcp.json, then .github/mcp.json
# - mcp_prepare_agent materializes Codex config from the shared MCP manifest
# - mcp_append_agent_args adds engine-specific non-interactive approval flags
# - Codex MCP servers are configured in mcp_prepare_agent; other engines use CLI flags
#######################################

#######################################
# mcp_append_agent_args: Add engine-specific MCP approval flags to an ARGS array
#
# Globals:
#   None
#
# Arguments:
#   $1 - Name of the ARGS array variable (nameref)
#   $2 - Engine name (claude|copilot|codex|cursor)
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function mcp_append_agent_args {
    local -n args_ref=$1
    local engine="${2:?engine required}"

    case "${engine}" in
        claude)
            args_ref+=(--settings '{"enableAllProjectMcpServers":true}')
            ;;
        copilot)
            args_ref+=(--allow-all-tools)
            ;;
        cursor)
            args_ref+=(--approve-mcps)
            ;;
        codex) ;;
    esac
}

#######################################
# mcp_prepare_agent: Enable MCP servers for the selected engine in CI
#
# Description:
#   Codex does not read project .mcp.json automatically. When AGENT_ENGINE is codex,
#   render an isolated CODEX_HOME/config.toml from the shared MCP manifest.
#
# Globals:
#   CODEX_HOME - Set for codex runs to an isolated config directory
#   RUNNER_TEMP - GitHub Actions temp directory used for the default CODEX_HOME parent
#
# Arguments:
#   $1 - Engine name (claude|copilot|codex|cursor)
#   $2 - Workspace root (default: .)
#
# Outputs:
#   None
#
# Returns:
#   0 when setup completes or MCP is not configured
#
#######################################
function mcp_prepare_agent {
    local engine="${1:?engine required}"
    local root="${2:-.}"
    local mcp_json codex_home

    if [[ ${engine} != "codex" ]]; then
        return 0
    fi

    if ! mcp_json="$(mcp_resolve_json_path "${root}")"; then
        return 0
    fi

    codex_home="${CODEX_HOME:-${RUNNER_TEMP:-/tmp}/loop-codex-home}"
    export CODEX_HOME="${codex_home}"
    mkdir -p "${CODEX_HOME}"
    mcp_write_codex_config "${mcp_json}" "${CODEX_HOME}/config.toml"
}

#######################################
# mcp_resolve_json_path: Locate the shared MCP manifest for a workspace root
#
# Description:
#   Prefer the git toplevel from the caller's current directory so a relative
#   working_directory label is not appended twice when the step already cd'd
#   into that directory.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Workspace root hint (default: .)
#
# Outputs:
#   Manifest path to stdout, 1 when none exists
#
# Returns:
#   0 on success
#
#######################################
function mcp_resolve_json_path {
    local root="${1:-.}"
    local candidate search_root

    if [[ ${root} == "." ]]; then
        search_root="$(git rev-parse --show-toplevel 2> /dev/null || pwd)"
    elif [[ ${root} == /* ]]; then
        search_root="$(git -C "${root}" rev-parse --show-toplevel 2> /dev/null || printf '%s' "${root}")"
    else
        search_root="$(git rev-parse --show-toplevel 2> /dev/null || pwd)"
    fi

    for candidate in \
        "${search_root}/.mcp.json" \
        "${search_root}/.cursor/mcp.json" \
        "${search_root}/.github/mcp.json"; do
        if [[ -f ${candidate} ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done

    return 1
}

#######################################
# mcp_write_codex_config: Render Codex config.toml MCP tables from mcp.json
#
# Globals:
#   None
#
# Arguments:
#   $1 - Source mcp.json path
#   $2 - Destination config.toml path
#
# Outputs:
#   None
#
# Returns:
#   0 on success, 1 when jq conversion fails
#
#######################################
function mcp_write_codex_config {
    local mcp_json="${1:?mcp_json required}"
    local config_toml="${2:?config_toml required}"

    if ! jq -r '
        .mcpServers
        | to_entries[]
        # Only command (stdio) servers are written; a URL server has no command to run
        | select(.value.command != null)
        | . as $entry
        | "[mcp_servers.\($entry.key)]",
          "command = \($entry.value.command | @json)",
          (if ($entry.value.args // [] | length) > 0
              then "args = " + (($entry.value.args // []) | @json)
              else empty
           end),
          (if ($entry.value.env // {} | length) > 0
              then "[mcp_servers.\($entry.key).env]",
                   ($entry.value.env | to_entries[] | "\(.key) = \(.value | tostring | @json)")
              else empty
           end),
          ""
    ' "${mcp_json}" > "${config_toml}"; then
        return 1
    fi
}
