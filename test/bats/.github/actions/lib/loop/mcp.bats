#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

bats_require_minimum_version 1.5.0

# Tests for .github/actions/lib/loop/mcp.sh

# Use cases:
# - mcp_append_agent_args adds engine-specific MCP approval flags
# - mcp_prepare_agent writes Codex config into CODEX_HOME
# - mcp_resolve_json_path finds git root from relative working directory
# - mcp_resolve_json_path prefers .mcp.json
# - mcp_write_codex_config renders stdio servers from mcp.json
# - mcp_write_codex_config skips URL servers and escapes quotes in command and env values

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/_all.sh"
    MCP_ROOT="${BATS_TEST_TMPDIR}/workspace"
    mkdir -p "${MCP_ROOT}/.cursor"
    cat > "${MCP_ROOT}/.mcp.json" << 'EOF'
{
  "mcpServers": {
    "fetch": {
      "type": "stdio",
      "command": "uvx",
      "args": ["mcp-server-fetch==2025.4.7"]
    },
    "context7": {
      "type": "stdio",
      "command": "npx",
      "args": ["-y", "@upstash/context7-mcp@2.2.5"]
    }
  }
}
EOF
    cp "${MCP_ROOT}/.mcp.json" "${MCP_ROOT}/.cursor/mcp.json"
}

@test "mcp_append_agent_args adds engine-specific MCP approval flags" {
    local -a args=()

    mcp_append_agent_args args cursor
    [[ " ${args[*]} " == *" --approve-mcps "* ]]

    args=()
    mcp_append_agent_args args claude
    [[ " ${args[*]} " == *" --settings "* ]]
    [[ " ${args[*]} " == *"enableAllProjectMcpServers"* ]]

    args=()
    mcp_append_agent_args args copilot
    [[ " ${args[*]} " == *" --allow-all-tools "* ]]
}

@test "mcp_prepare_agent writes Codex config into CODEX_HOME" {
    CODEX_HOME="${BATS_TEST_TMPDIR}/codex-home"
    export CODEX_HOME

    mcp_prepare_agent codex "${MCP_ROOT}"

    [ -f "${CODEX_HOME}/config.toml" ]
    grep -Fq '[mcp_servers.fetch]' "${CODEX_HOME}/config.toml"
}

@test "mcp_resolve_json_path finds git root from relative working directory" {
    local subdir="${MCP_ROOT}/subdir"
    local output

    git -C "${MCP_ROOT}" init -q
    mkdir -p "${subdir}"
    pushd "${subdir}" > /dev/null
    output="$(mcp_resolve_json_path "subdir")"
    popd > /dev/null

    [ "${output}" = "${MCP_ROOT}/.mcp.json" ]
}

@test "mcp_resolve_json_path prefers .mcp.json" {
    run mcp_resolve_json_path "${MCP_ROOT}"
    [ "$status" -eq 0 ]
    [ "${output}" = "${MCP_ROOT}/.mcp.json" ]
}

@test "mcp_write_codex_config renders stdio servers from mcp.json" {
    local config_toml="${BATS_TEST_TMPDIR}/config.toml"

    mcp_write_codex_config "${MCP_ROOT}/.mcp.json" "${config_toml}"

    grep -Fq '[mcp_servers.fetch]' "${config_toml}"
    grep -Fq 'command = "uvx"' "${config_toml}"
    grep -Fq 'mcp-server-fetch==2025.4.7' "${config_toml}"
    grep -Fq '[mcp_servers.context7]' "${config_toml}"
}

@test "mcp_write_codex_config skips URL servers and escapes quotes in command and env values" {
    local config_toml="${BATS_TEST_TMPDIR}/quoted.toml"

    printf '%s\n' '{"mcpServers":{"remote":{"type":"http","url":"https://mcp.example.com"},"local":{"command":"say \"hi\"","env":{"A":"b\"c","N":1}}}}' \
        > "${BATS_TEST_TMPDIR}/quoted.json"
    mcp_write_codex_config "${BATS_TEST_TMPDIR}/quoted.json" "${config_toml}"

    run ! grep -q 'remote' "${config_toml}"
    grep -Fxq 'command = "say \"hi\""' "${config_toml}"
    grep -Fxq 'A = "b\"c"' "${config_toml}"
    grep -Fxq 'N = "1"' "${config_toml}"
}
