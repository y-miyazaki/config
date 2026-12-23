#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-install-cli/lib/install.sh

# Use cases:
# - install.sh reads AGENT_ENGINE / AGENT_CLI_VERSION and ignores the legacy
#   ENGINE / CLI_VERSION names
# - install.sh rejects unsupported engine
# - install.sh resolves pinned npm package version
# - install.sh resolves latest npm package version via npm view
# - install.sh installs cursor CLI, ignores AGENT_CLI_VERSION, reports version=unpinned and warns
# - install.sh installs cursor CLI and appends bindir to GITHUB_PATH
# - install.sh keeps npm install scripts for claude (native binary postinstall)
# - install.sh skips npm install scripts for copilot and codex
# - install.sh warns when an npm CLI is installed unpinned (latest)
# - install.sh does not warn when an npm CLI is pinned
# - install.sh installs npm packages under RUNNER_TEMP, not the checkout, and appends the bindir to GITHUB_PATH
# - install.sh fails when the npm package provides no bindir

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

INSTALL_SCRIPT="$(bats_workspace_root)/.github/actions/loop-install-cli/lib/install.sh"

setup() {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    TEST_HOME="${BATS_TEST_TMPDIR}/home"
    WORKDIR="${BATS_TEST_TMPDIR}/workdir"
    RUNNER_TEMP="${BATS_TEST_TMPDIR}/runner_temp"
    mkdir -p "${MOCK_BIN}" "${TEST_HOME}" "${WORKDIR}" "${RUNNER_TEMP}"
    GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github_output"
    GITHUB_PATH="${BATS_TEST_TMPDIR}/github_path"
    : > "${GITHUB_OUTPUT}"
    : > "${GITHUB_PATH}"
    export HOME="${TEST_HOME}"
}

install_run() {
    run bash -c "cd '${WORKDIR}' && env \
        PATH='${MOCK_BIN}:${PATH}' \
        AGENT_ENGINE='${AGENT_ENGINE}' \
        AGENT_CLI_VERSION='${AGENT_CLI_VERSION}' \
        GITHUB_OUTPUT='${GITHUB_OUTPUT}' \
        GITHUB_PATH='${GITHUB_PATH}' \
        HOME='${TEST_HOME}' \
        RUNNER_TEMP='${RUNNER_TEMP}' \
        bash '${INSTALL_SCRIPT}'"
}

@test "install.sh ignores the legacy ENGINE and CLI_VERSION names" {
    cat > "${MOCK_BIN}/npm" << 'EOF2'
#!/usr/bin/env bash
if [[ $1 == "install" ]]; then
    mkdir -p "${RUNNER_TEMP}/agent-cli/node_modules/.bin"
    exit 0
fi
echo "unexpected npm invocation: $*" >&2
exit 1
EOF2
    chmod +x "${MOCK_BIN}/npm"

    run bash -c "cd '${WORKDIR}' && env \
        PATH='${MOCK_BIN}:${PATH}' \
        ENGINE='claude' \
        CLI_VERSION='1.2.3' \
        GITHUB_OUTPUT='${GITHUB_OUTPUT}' \
        GITHUB_PATH='${GITHUB_PATH}' \
        HOME='${TEST_HOME}' \
        RUNNER_TEMP='${RUNNER_TEMP}' \
        bash '${INSTALL_SCRIPT}'"
    [ "$status" -ne 0 ]
    [[ ${output} == *"AGENT_ENGINE"* ]]
    [ ! -s "${GITHUB_OUTPUT}" ]

    AGENT_ENGINE="claude"
    run bash -c "cd '${WORKDIR}' && env \
        PATH='${MOCK_BIN}:${PATH}' \
        AGENT_ENGINE='${AGENT_ENGINE}' \
        AGENT_CLI_VERSION='1.2.3' \
        CLI_VERSION='9.9.9' \
        GITHUB_OUTPUT='${GITHUB_OUTPUT}' \
        GITHUB_PATH='${GITHUB_PATH}' \
        HOME='${TEST_HOME}' \
        RUNNER_TEMP='${RUNNER_TEMP}' \
        bash '${INSTALL_SCRIPT}'"
    [ "$status" -eq 0 ]
    [ "$(cat "${GITHUB_OUTPUT}")" = $'package=@anthropic-ai/claude-code\nversion=1.2.3' ]
}

@test "install.sh rejects unsupported engine" {
    AGENT_ENGINE="unknown"
    AGENT_CLI_VERSION="latest"
    install_run
    [ "$status" -eq 1 ]
}

@test "install.sh resolves pinned npm package version" {
    cat > "${MOCK_BIN}/npm" << 'EOF'
#!/usr/bin/env bash
if [[ $1 == "install" ]]; then
    mkdir -p "${RUNNER_TEMP}/agent-cli/node_modules/.bin"
    exit 0
fi
echo "unexpected npm invocation: $*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/npm"

    AGENT_ENGINE="claude"
    AGENT_CLI_VERSION="1.2.3"
    install_run
    [ "$status" -eq 0 ]
    grep -Fx 'package=@anthropic-ai/claude-code' "${GITHUB_OUTPUT}"
    grep -Fx 'version=1.2.3' "${GITHUB_OUTPUT}"
}

@test "install.sh resolves latest npm package version via npm view" {
    cat > "${MOCK_BIN}/npm" << 'EOF'
#!/usr/bin/env bash
case "$1" in
    view)
        echo "9.9.9"
        ;;
    install)
        mkdir -p "${RUNNER_TEMP}/agent-cli/node_modules/.bin"
        exit 0
        ;;
    *)
        echo "unexpected npm invocation: $*" >&2
        exit 1
        ;;
esac
EOF
    chmod +x "${MOCK_BIN}/npm"

    AGENT_ENGINE="codex"
    AGENT_CLI_VERSION="latest"
    install_run
    [ "$status" -eq 0 ]
    grep -Fx 'package=@openai/codex' "${GITHUB_OUTPUT}"
    grep -Fx 'version=9.9.9' "${GITHUB_OUTPUT}"
}

@test "install.sh installs cursor CLI and appends bindir to GITHUB_PATH" {
    cat > "${MOCK_BIN}/curl" << 'EOF'
#!/usr/bin/env bash
if [[ $1 == "https://cursor.com/install" ]]; then
    mkdir -p "${HOME}/.local/bin"
    printf '#!/bin/sh\nexit 0\n' > "${HOME}/.local/bin/agent"
    chmod +x "${HOME}/.local/bin/agent"
    exit 0
fi
echo "unexpected curl invocation: $*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/curl"

    AGENT_ENGINE="cursor"
    AGENT_CLI_VERSION="2.0.0"
    install_run
    [ "$status" -eq 0 ]
    grep -Fx 'package=cursor' "${GITHUB_OUTPUT}"
    grep -Fx 'version=unpinned' "${GITHUB_OUTPUT}"
    [[ ${output} == *"unpinned and unverified"* ]]
    grep -Fx "${TEST_HOME}/.local/bin" "${GITHUB_PATH}"
}

@test "install.sh appends the npm package bindir to GITHUB_PATH" {
    cat > "${MOCK_BIN}/npm" << 'EOF'
#!/usr/bin/env bash
if [[ $1 == "install" ]]; then
    mkdir -p "${RUNNER_TEMP}/agent-cli/node_modules/.bin"
    printf '#!/bin/sh\nexit 0\n' > "${RUNNER_TEMP}/agent-cli/node_modules/.bin/claude"
    chmod +x "${RUNNER_TEMP}/agent-cli/node_modules/.bin/claude"
    exit 0
fi
echo "unexpected npm invocation: $*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/npm"

    AGENT_ENGINE="claude"
    AGENT_CLI_VERSION="1.2.3"
    install_run
    [ "$status" -eq 0 ]
    grep -Fx "${RUNNER_TEMP}/agent-cli/node_modules/.bin" "${GITHUB_PATH}"
    # Nothing is installed into the checkout: harvest would commit it as maker edits.
    [ -z "$(ls -A "${WORKDIR}")" ]
}

@test "install.sh fails when the npm package provides no bindir" {
    cat > "${MOCK_BIN}/npm" << 'EOF'
#!/usr/bin/env bash
if [[ $1 == "install" ]]; then
    exit 0
fi
echo "unexpected npm invocation: $*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/npm"

    AGENT_ENGINE="claude"
    AGENT_CLI_VERSION="1.2.3"
    install_run
    [ "$status" -eq 1 ]
    [[ ${output} == *"installed without"* ]]
}

write_npm_mock() {
    cat > "${MOCK_BIN}/npm" << 'EOF2'
#!/usr/bin/env bash
case "$1" in
    view) echo "9.9.9" ;;
    install)
        echo "$*" > "${NPM_ARGS_FILE}"
        mkdir -p "${RUNNER_TEMP}/agent-cli/node_modules/.bin"
        ;;
    *) exit 1 ;;
esac
EOF2
    chmod +x "${MOCK_BIN}/npm"
    export NPM_ARGS_FILE="${BATS_TEST_TMPDIR}/npm_args"
}

@test "install.sh keeps npm install scripts for claude" {
    write_npm_mock
    AGENT_ENGINE="claude"
    AGENT_CLI_VERSION="1.2.3"
    install_run
    [ "$status" -eq 0 ]
    [ "$(cat "${NPM_ARGS_FILE}")" = "install @anthropic-ai/claude-code@1.2.3 --prefix ${RUNNER_TEMP}/agent-cli --no-save" ]
}

@test "install.sh skips npm install scripts for copilot and codex" {
    write_npm_mock
    AGENT_ENGINE="copilot"
    AGENT_CLI_VERSION="1.2.3"
    install_run
    [ "$status" -eq 0 ]
    [ "$(cat "${NPM_ARGS_FILE}")" = "install @github/copilot@1.2.3 --prefix ${RUNNER_TEMP}/agent-cli --no-save --ignore-scripts" ]
    AGENT_ENGINE="codex"
    install_run
    [ "$status" -eq 0 ]
    [ "$(cat "${NPM_ARGS_FILE}")" = "install @openai/codex@1.2.3 --prefix ${RUNNER_TEMP}/agent-cli --no-save --ignore-scripts" ]
}

@test "install.sh warns when an npm CLI is installed unpinned" {
    write_npm_mock
    AGENT_ENGINE="codex"
    AGENT_CLI_VERSION="latest"
    install_run
    [ "$status" -eq 0 ]
    [[ ${output} == *"::warning::@openai/codex is installed unpinned (latest=9.9.9)"* ]]
}

@test "install.sh does not warn when an npm CLI is pinned" {
    write_npm_mock
    AGENT_ENGINE="codex"
    AGENT_CLI_VERSION="1.2.3"
    install_run
    [ "$status" -eq 0 ]
    [[ ${output} != *"::warning::"* ]]
}
