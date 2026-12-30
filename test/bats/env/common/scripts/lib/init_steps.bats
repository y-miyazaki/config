#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154
bats_require_minimum_version 1.5.0

# Tests for env/common/scripts/lib/init_steps.sh
#
# Use cases:
# - resolve_repo_root prints the git root of the workspace and falls back to the workspace folder outside git
# - index_codebase_memory indexes the whole root in one call when the tool accepts it
# - a "too broad" refusal falls back to one project per git-tracked top-level directory
# - the fallback names projects <repo-basename>-<directory> without a leading dot and skips untracked directories
# - any other indexing failure warns on stderr and does not fall back
# - index_codebase_memory is skipped silently when codebase-memory-mcp is missing
# - auto-index settings are applied after indexing
# - configure_claude_permission_mode writes the mode to the Claude user settings and keeps every other key
# - configure_claude_permission_mode changes nothing when the variable is unset or empty, and warns without writing on a mode it does not accept, broken settings JSON, settings it cannot read or replace, or a missing jq
# - install_mise writes profile.d with the real node directory ahead of the mise shims, skips it without the shims directory, and is silent without mise
# - install_mise_global_tools sets the node and uv pinned by mise.toml as mise globals without the lock
# - install_mise_global_tools warns and skips a tool mise.toml does not pin, and is silent without mise or mise.toml
# - install_extension delegates to the mise task install-extension from the repository root, warns when the task fails, and is silent without mise
# - install_pre_commit runs prek install for the pre-commit and commit-msg hooks, and is silent without prek or without .pre-commit-config.yaml
# - install_claude_plugins adds marketplaces then plugins in user scope, skips user-scope entries already installed, warns and continues on a failed install or an unknown directive, and is silent without claude or the list file

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    REPO_ROOT="$(bats_workspace_root)"
    SCRIPT="${REPO_ROOT}/env/common/scripts/lib/init_steps.sh"
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    CALL_LOG="${BATS_TEST_TMPDIR}/calls.log"
    WORK="${BATS_TEST_TMPDIR}/work/myrepo"
    mkdir -p "${MOCK_BIN}" "${WORK}/scripts" "${WORK}/.apm" "${WORK}/untracked"
    : > "${CALL_LOG}"
    : > "${WORK}/top.txt"
    : > "${WORK}/scripts/a.sh"
    : > "${WORK}/.apm/b.yml"
    : > "${WORK}/untracked/c.txt"
    git -C "${WORK}" init -q
    git -C "${WORK}" add top.txt scripts .apm
    export CALL_LOG WORK
    write_mock ok
}

# write_mock: Install a codebase-memory-mcp mock; $1 = behavior for the whole root (ok|broad|fail)
write_mock() {
    local mode="$1"
    cat > "${MOCK_BIN}/codebase-memory-mcp" << EOF
#!/usr/bin/env bash
if [[ "\$1" == "cli" ]]; then
    input="\$(cat)"
    echo "index \${input}" >> "${CALL_LOG}"
    path="\$(printf '%s' "\${input}" | jq -r .repo_path)"
    if [[ "\${path}" == "${WORK}" ]]; then
        case "${mode}" in
            broad) echo "\${path}: path is too broad to index as one root; name a project directory below it" >&2; exit 1 ;;
            fail) echo "boom" >&2; exit 1 ;;
        esac
    fi
    exit 0
fi
echo "\$*" >> "${CALL_LOG}"
EOF
    chmod +x "${MOCK_BIN}/codebase-memory-mcp"
}

# run_index: Source init_steps.sh and run index_codebase_memory against the work repository
run_index() {
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && index_codebase_memory"
}

teardown() {
    rm -rf "${BATS_TEST_TMPDIR}/work" "${MOCK_BIN}"
}

@test "resolve_repo_root prints the git root of the workspace" {
    run bash -c "source '${SCRIPT}' && WORKSPACE='${WORK}' && resolve_repo_root"
    [ "$status" -eq 0 ]
    [ "$output" = "${WORK}" ]
}

@test "resolve_repo_root falls back to the workspace folder outside git" {
    local outside="${BATS_TEST_TMPDIR}/not_git"
    mkdir -p "${outside}"
    run bash -c "cd '${outside}' && source '${SCRIPT}' && WORKSPACE='${outside}' && resolve_repo_root"
    [ "$status" -eq 0 ]
    [ "$output" = "${outside}" ]
}

@test "index_codebase_memory is skipped silently when codebase-memory-mcp is missing" {
    rm -f "${MOCK_BIN}/codebase-memory-mcp"
    run env PATH="${MOCK_BIN}:/usr/bin:/bin" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && index_codebase_memory"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "a too broad refusal falls back to one project per git-tracked top-level directory" {
    write_mock broad
    run_index
    [ "$status" -eq 0 ]
    [[ $output == *"as myrepo-apm"* ]]
    [[ $output == *"as myrepo-scripts"* ]]
    [ "$(grep -c '^index' "${CALL_LOG}")" -eq 3 ]
}

@test "any other indexing failure warns and does not fall back" {
    write_mock fail
    run_index
    [ "$status" -eq 0 ]
    [[ $output == *"[warn] codebase-memory-mcp indexing failed: boom"* ]]
    [ "$(grep -c '^index' "${CALL_LOG}")" -eq 1 ]
}

@test "auto-index settings are applied after indexing" {
    run_index
    [ "$status" -eq 0 ]
    grep -q "config set auto_index true" "${CALL_LOG}"
    grep -q "config set auto_index_limit 50000" "${CALL_LOG}"
}

@test "the fallback skips directories that git does not track" {
    write_mock broad
    run_index
    [ "$status" -eq 0 ]
    [[ $output != *"untracked"* ]]
}

@test "the whole root is indexed in one call when the tool accepts it" {
    run_index
    [ "$status" -eq 0 ]
    [ "$(grep -c '^index' "${CALL_LOG}")" -eq 1 ]
    [[ $output == *"indexed ${WORK}"* ]]
}

# write_mise_mock: Install a mise mock; $1 = node version printed by "mise current node" (empty prints nothing)
write_mise_mock() {
    local version="$1"
    cat > "${MOCK_BIN}/mise" << EOF
#!/usr/bin/env bash
if [[ "\$1" == "current" ]]; then
    [[ -n "${version}" ]] && echo "${version}"
    exit 0
fi
echo "MISE_LOCKED=\${MISE_LOCKED:-unset} \$*" >> "${CALL_LOG}"
EOF
    chmod +x "${MOCK_BIN}/mise"
}

# run_install_mise: Run install_mise with HOME under BATS_TEST_TMPDIR and a sudo mock that captures the profile.d file
run_install_mise() {
    cat > "${MOCK_BIN}/sudo" << EOF
#!/usr/bin/env bash
[[ "\$1" == "tee" ]] && cat > "${BATS_TEST_TMPDIR}/profile.sh"
exit 0
EOF
    chmod +x "${MOCK_BIN}/sudo"
    run env PATH="${MOCK_BIN}:/usr/bin:/bin" HOME="${BATS_TEST_TMPDIR}/home" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_mise"
}

@test "install_mise puts the real node directory ahead of the shims in profile.d" {
    : > "${WORK}/mise.toml"
    mkdir -p "${BATS_TEST_TMPDIR}/home/.local/share/mise/shims"
    write_mise_mock "24.22.3"
    run_install_mise
    [ "$status" -eq 0 ]
    local mise_dir="${BATS_TEST_TMPDIR}/home/.local/share/mise"
    grep -qxF "export PATH=\"${mise_dir}/installs/node/latest/bin:${mise_dir}/shims:\$PATH\"" "${BATS_TEST_TMPDIR}/profile.sh"
}

@test "install_mise skips profile.d when the shims directory is missing" {
    : > "${WORK}/mise.toml"
    write_mise_mock "24.22.3"
    run_install_mise
    [ "$status" -eq 0 ]
    [ ! -e "${BATS_TEST_TMPDIR}/profile.sh" ]
}

@test "install_mise is silent without mise" {
    : > "${WORK}/mise.toml"
    mkdir -p "${BATS_TEST_TMPDIR}/home/.local/share/mise/shims"
    run_install_mise
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [ ! -e "${BATS_TEST_TMPDIR}/profile.sh" ]
}

@test "install_mise_global_tools is silent without mise" {
    : > "${WORK}/mise.toml"
    run env PATH="${MOCK_BIN}:/usr/bin:/bin" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_mise_global_tools"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "install_mise_global_tools is silent without mise.toml" {
    write_mise_mock "24.22.3"
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_mise_global_tools"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [ ! -s "${CALL_LOG}" ]
}

@test "install_mise_global_tools sets the pinned node and uv as global without the lock" {
    : > "${WORK}/mise.toml"
    write_mise_mock "24.22.3"
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_mise_global_tools"
    [ "$status" -eq 0 ]
    grep -qx "MISE_LOCKED=0 use -g node@24.22.3" "${CALL_LOG}"
    grep -qx "MISE_LOCKED=0 use -g aqua:astral-sh/uv@24.22.3" "${CALL_LOG}"
}

@test "install_mise_global_tools warns and skips tools mise.toml does not pin" {
    : > "${WORK}/mise.toml"
    write_mise_mock ""
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_mise_global_tools"
    [ "$status" -eq 0 ]
    [[ $output == *"[warn] mise global node skipped"* ]]
    [[ $output == *"[warn] mise global aqua:astral-sh/uv skipped"* ]]
    [ ! -s "${CALL_LOG}" ]
}

# write_claude_mock: Install a claude mock that logs its arguments and answers the list commands
# from the files MOCK_PLUGINS_JSON / MOCK_MARKETPLACES_JSON; the install of $FAIL_PLUGIN fails
write_claude_mock() {
    cat > "${MOCK_BIN}/claude" << 'MOCK'
#!/usr/bin/env bash
echo "$*" >> "${CALL_LOG}"
case "$1 $2 $3" in
    "plugin install "* | "plugin marketplace add") cat > /dev/null ;;
esac
case "$1 $2 $3" in
    "plugin list --json") cat "${MOCK_PLUGINS_JSON}" ;;
    "plugin marketplace list") cat "${MOCK_MARKETPLACES_JSON}" ;;
    "plugin install "*) [[ $3 == "${FAIL_PLUGIN:-}" ]] && exit 1 ;;
esac
exit 0
MOCK
    chmod +x "${MOCK_BIN}/claude"
    MOCK_PLUGINS_JSON="${BATS_TEST_TMPDIR}/plugins.json"
    MOCK_MARKETPLACES_JSON="${BATS_TEST_TMPDIR}/marketplaces.json"
    printf '[]' > "${MOCK_PLUGINS_JSON}"
    printf '[]' > "${MOCK_MARKETPLACES_JSON}"
    export MOCK_PLUGINS_JSON MOCK_MARKETPLACES_JSON
    mkdir -p "${WORK}/env/common"
}

# run_plugins: Source init_steps.sh and run install_claude_plugins against the work repository
run_plugins() {
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_claude_plugins"
}

@test "install_claude_plugins is silent without claude" {
    if PATH=/usr/bin:/bin command -v claude > /dev/null 2>&1; then
        skip "claude is on the system PATH"
    fi
    mkdir -p "${WORK}/env/common"
    printf 'plugin a@b\n' > "${WORK}/env/common/claude_plugins.txt"
    run env PATH=/usr/bin:/bin bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_claude_plugins"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "install_claude_plugins is silent when the list file is absent" {
    write_claude_mock
    run_plugins
    [ "$status" -eq 0 ]
    [ ! -s "${CALL_LOG}" ]
}

@test "install_claude_plugins adds the marketplaces first and installs the plugins in user scope" {
    write_claude_mock
    printf '# comment\n\nmarketplace owner/repo\nplugin tool@repo   # trailing text\n' > "${WORK}/env/common/claude_plugins.txt"
    run_plugins
    [ "$status" -eq 0 ]
    grep -qx "plugin marketplace add owner/repo --scope user" "${CALL_LOG}"
    grep -qx "plugin install tool@repo --scope user" "${CALL_LOG}"
    [ "$(grep -n 'marketplace add' "${CALL_LOG}" | cut -d: -f1)" -lt "$(grep -n 'plugin install' "${CALL_LOG}" | cut -d: -f1)" ]
}

@test "install_claude_plugins skips what is already installed in user scope but not a local-scope install" {
    write_claude_mock
    printf '[{"name":"m","repo":"owner/repo"}]' > "${MOCK_MARKETPLACES_JSON}"
    printf '[{"id":"tool@repo","scope":"user"},{"id":"other@repo","scope":"local"}]' > "${MOCK_PLUGINS_JSON}"
    printf 'marketplace owner/repo\nplugin tool@repo\nplugin other@repo\n' > "${WORK}/env/common/claude_plugins.txt"
    run_plugins
    [ "$status" -eq 0 ]
    run ! grep -q "marketplace add" "${CALL_LOG}"
    run ! grep -qx "plugin install tool@repo --scope user" "${CALL_LOG}"
    grep -qx "plugin install other@repo --scope user" "${CALL_LOG}"
}

@test "install_claude_plugins warns on a failed install and continues with the next line" {
    write_claude_mock
    printf 'plugin bad@repo\nplugin good@repo\n' > "${WORK}/env/common/claude_plugins.txt"
    FAIL_PLUGIN="bad@repo" run_plugins
    [ "$status" -eq 0 ]
    [[ $output == *"[warn] claude plugin install bad@repo failed"* ]]
    grep -qx "plugin install good@repo --scope user" "${CALL_LOG}"
}

@test "install_claude_plugins warns on an unknown directive and ignores an empty list" {
    write_claude_mock
    printf 'bogus x\n' > "${WORK}/env/common/claude_plugins.txt"
    run_plugins
    [ "$status" -eq 0 ]
    [[ $output == *"unknown directive 'bogus'"* ]]
    : > "${WORK}/env/common/claude_plugins.txt"
    : > "${CALL_LOG}"
    run_plugins
    [ "$status" -eq 0 ]
    run ! grep -q "install\|marketplace add" "${CALL_LOG}"
}

@test "install_claude_plugins skips a marketplace already pinned to the same ref and re-adds it for another ref" {
    write_claude_mock
    printf '[{"name":"m","repo":"owner/repo","ref":"v1"}]' > "${MOCK_MARKETPLACES_JSON}"
    printf 'marketplace owner/repo#v1\nmarketplace owner/repo#v2\n' > "${WORK}/env/common/claude_plugins.txt"
    run_plugins
    [ "$status" -eq 0 ]
    run ! grep -qx "plugin marketplace add owner/repo#v1 --scope user" "${CALL_LOG}"
    grep -qx "plugin marketplace remove m" "${CALL_LOG}"
    grep -qx "plugin marketplace add owner/repo#v2 --scope user" "${CALL_LOG}"
    [ "$(grep -n 'marketplace remove' "${CALL_LOG}" | cut -d: -f1)" -lt "$(grep -n 'marketplace add owner/repo#v2' "${CALL_LOG}" | cut -d: -f1)" ]
}

@test "install_claude_plugins does not remove a marketplace that is not registered yet" {
    write_claude_mock
    printf 'marketplace owner/repo#v1\n' > "${WORK}/env/common/claude_plugins.txt"
    run_plugins
    [ "$status" -eq 0 ]
    run ! grep -q "marketplace remove" "${CALL_LOG}"
    grep -qx "plugin marketplace add owner/repo#v1 --scope user" "${CALL_LOG}"
}

@test "install_claude_plugins processes every line even when claude reads stdin and the last line has no newline" {
    write_claude_mock
    printf 'plugin a@r\nplugin b@r\nplugin c@r' > "${WORK}/env/common/claude_plugins.txt"
    run_plugins
    [ "$status" -eq 0 ]
    grep -qx "plugin install a@r --scope user" "${CALL_LOG}"
    grep -qx "plugin install b@r --scope user" "${CALL_LOG}"
    grep -qx "plugin install c@r --scope user" "${CALL_LOG}"
}

@test "install_claude_plugins warns once and skips when jq is missing" {
    write_claude_mock
    printf 'plugin a@r\n' > "${WORK}/env/common/claude_plugins.txt"
    if PATH=/usr/bin:/bin command -v jq > /dev/null 2>&1; then
        skip "jq is on the system PATH"
    fi
    run env PATH="${MOCK_BIN}:/usr/bin:/bin" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_claude_plugins"
    [ "$status" -eq 0 ]
    [[ $output == *"jq is required"* ]]
}

@test "install_claude_plugins reads a SHA pin with a trailing tag comment and compares the SHA with the registered ref" {
    write_claude_mock
    sha="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    printf '[{"name":"m","repo":"owner/repo","ref":"%s"}]' "${sha}" > "${MOCK_MARKETPLACES_JSON}"
    printf 'marketplace owner/repo#%s # v1.0.0\nmarketplace other/repo#%s # v2.0.0\n' "${sha}" "${sha}" > "${WORK}/env/common/claude_plugins.txt"
    run_plugins
    [ "$status" -eq 0 ]
    run ! grep -q "owner/repo" "${CALL_LOG}"
    grep -qx "plugin marketplace add other/repo#${sha} --scope user" "${CALL_LOG}"
}

# write_mise_task_mock: Install a mise mock logging its cwd and arguments; $1 = exit status
write_mise_task_mock() {
    cat > "${MOCK_BIN}/mise" << EOF
#!/usr/bin/env bash
echo "\$PWD \$*" >> "${CALL_LOG}"
exit $1
EOF
    chmod +x "${MOCK_BIN}/mise"
}

@test "install_extension is silent without mise" {
    if PATH=/usr/bin:/bin command -v mise > /dev/null 2>&1; then
        skip "mise is on the system PATH"
    fi
    run env PATH=/usr/bin:/bin bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_extension"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "install_extension runs the mise task from the repository root" {
    write_mise_task_mock 0
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_extension"
    [ "$status" -eq 0 ]
    grep -qx "${WORK} run install-extension" "${CALL_LOG}"
}

@test "install_extension warns and returns 0 when the task fails" {
    write_mise_task_mock 1
    run --separate-stderr env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_extension"
    [ "$status" -eq 0 ]
    [[ $stderr == *"mise run install-extension failed"* ]]
}

@test "install_pre_commit installs the pre-commit and commit-msg hooks with prek" {
    printf '#!/bin/bash\necho "$*" >> "%s"\n' "${CALL_LOG}" > "${MOCK_BIN}/prek"
    chmod +x "${MOCK_BIN}/prek"
    : > "${WORK}/.pre-commit-config.yaml"
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_pre_commit"
    [ "$status" -eq 0 ]
    grep -qx 'install' "${CALL_LOG}"
    grep -qx 'install --hook-type commit-msg' "${CALL_LOG}"
}

@test "install_pre_commit is silent without a pre-commit config" {
    printf '#!/bin/bash\necho "$*" >> "%s"\n' "${CALL_LOG}" > "${MOCK_BIN}/prek"
    chmod +x "${MOCK_BIN}/prek"
    run env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_pre_commit"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [ ! -s "${CALL_LOG}" ]
}

@test "install_pre_commit warns when only the pre-commit hook install fails" {
    printf '#!/bin/bash\n[[ $* != install ]]\n' > "${MOCK_BIN}/prek"
    chmod +x "${MOCK_BIN}/prek"
    : > "${WORK}/.pre-commit-config.yaml"
    run --separate-stderr env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_pre_commit"
    [ "$status" -eq 0 ]
    [[ $stderr == *"prek install failed"* ]]
}

@test "install_pre_commit warns and returns 0 when prek install fails" {
    printf '#!/bin/bash\nexit 1\n' > "${MOCK_BIN}/prek"
    chmod +x "${MOCK_BIN}/prek"
    : > "${WORK}/.pre-commit-config.yaml"
    run --separate-stderr env PATH="${MOCK_BIN}:${PATH}" bash -c "source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_pre_commit"
    [ "$status" -eq 0 ]
    [[ $stderr == *"prek install failed"* ]]
}

@test "install_pre_commit is silent without prek" {
    : > "${WORK}/.pre-commit-config.yaml"
    run env PATH=/usr/bin:/bin bash -c "command -v prek > /dev/null 2>&1 && exit 99; source '${SCRIPT}' && REPO_ROOT='${WORK}' && install_pre_commit"
    [ "$status" -ne 99 ] || skip "prek is on the system PATH"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# run_permission_mode: Run configure_claude_permission_mode with $1 as the mode and claude-config as the settings directory
run_permission_mode() {
    run env CLAUDE_CONFIG_DIR="${BATS_TEST_TMPDIR}/claude-config" CLAUDE_DEFAULT_PERMISSION_MODE="$1" \
        bash -c "set -euo pipefail; source '${SCRIPT}'; configure_claude_permission_mode"
}

@test "configure_claude_permission_mode creates the user settings with the mode" {
    run_permission_mode auto
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [ "$(jq -c . "${BATS_TEST_TMPDIR}/claude-config/settings.json")" = '{"permissions":{"defaultMode":"auto"}}' ]
}

@test "configure_claude_permission_mode replaces the mode and keeps the other settings" {
    mkdir -p "${BATS_TEST_TMPDIR}/claude-config"
    echo '{"theme":"dark","permissions":{"allow":["Bash(ls)"],"defaultMode":"plan"}}' > "${BATS_TEST_TMPDIR}/claude-config/settings.json"
    run_permission_mode default
    [ "$status" -eq 0 ]
    [ "$(jq -c . "${BATS_TEST_TMPDIR}/claude-config/settings.json")" = '{"theme":"dark","permissions":{"allow":["Bash(ls)"],"defaultMode":"default"}}' ]
}

@test "configure_claude_permission_mode changes nothing when the variable is empty or unset" {
    run_permission_mode ""
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    run env -u CLAUDE_DEFAULT_PERMISSION_MODE CLAUDE_CONFIG_DIR="${BATS_TEST_TMPDIR}/claude-config" \
        bash -c "set -euo pipefail; source '${SCRIPT}'; configure_claude_permission_mode"
    [ "$status" -eq 0 ]
    [ ! -e "${BATS_TEST_TMPDIR}/claude-config" ]
}

@test "configure_claude_permission_mode refuses bypassPermissions and unknown modes" {
    local mode
    for mode in bypassPermissions Auto bogus; do
        run_permission_mode "${mode}"
        [ "$status" -eq 0 ]
        [[ $output == *"[warn]"*"'${mode}' is not accepted"* ]]
        [ ! -e "${BATS_TEST_TMPDIR}/claude-config" ]
    done
}

@test "configure_claude_permission_mode leaves broken settings JSON untouched" {
    mkdir -p "${BATS_TEST_TMPDIR}/claude-config"
    echo '{"theme":' > "${BATS_TEST_TMPDIR}/claude-config/settings.json"
    run_permission_mode auto
    [ "$status" -eq 0 ]
    [[ $output == *"[warn]"*"not valid settings JSON"* ]]
    [ "$(cat "${BATS_TEST_TMPDIR}/claude-config/settings.json")" = '{"theme":' ]
}

@test "configure_claude_permission_mode warns and writes nothing without jq" {
    local bash_bin
    bash_bin="$(command -v bash)"
    run env PATH="${BATS_TEST_TMPDIR}/empty" CLAUDE_CONFIG_DIR="${BATS_TEST_TMPDIR}/claude-config" CLAUDE_DEFAULT_PERMISSION_MODE=auto \
        "${bash_bin}" -c "source '${SCRIPT}'; configure_claude_permission_mode"
    [ "$status" -eq 0 ]
    [[ $output == *"[warn] jq is required"* ]]
    [ ! -e "${BATS_TEST_TMPDIR}/claude-config" ]
}

@test "configure_claude_permission_mode warns and keeps the settings when they cannot be read" {
    mkdir -p "${BATS_TEST_TMPDIR}/claude-config" "${BATS_TEST_TMPDIR}/mock"
    echo '{"theme":"dark"}' > "${BATS_TEST_TMPDIR}/claude-config/settings.json"
    printf '#!/bin/bash\nexit 1\n' > "${BATS_TEST_TMPDIR}/mock/cat"
    chmod +x "${BATS_TEST_TMPDIR}/mock/cat"
    PATH="${BATS_TEST_TMPDIR}/mock:${PATH}" run_permission_mode auto
    [ "$status" -eq 0 ]
    [[ $output == *"[warn] could not read"* ]]
    [ "$(jq -c . "${BATS_TEST_TMPDIR}/claude-config/settings.json")" = '{"theme":"dark"}' ]
}

@test "configure_claude_permission_mode warns and keeps the settings when they cannot be replaced" {
    mkdir -p "${BATS_TEST_TMPDIR}/claude-config" "${BATS_TEST_TMPDIR}/mock"
    echo '{"theme":"dark"}' > "${BATS_TEST_TMPDIR}/claude-config/settings.json"
    printf '#!/bin/bash\nexit 1\n' > "${BATS_TEST_TMPDIR}/mock/mv"
    chmod +x "${BATS_TEST_TMPDIR}/mock/mv"
    PATH="${BATS_TEST_TMPDIR}/mock:${PATH}" run_permission_mode auto
    [ "$status" -eq 0 ]
    [[ $output == *"[warn] could not write"* ]]
    [ "$(jq -c . "${BATS_TEST_TMPDIR}/claude-config/settings.json")" = '{"theme":"dark"}' ]
    [ ! -e "${BATS_TEST_TMPDIR}/claude-config/settings.json.tmp" ]
}
