#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031,SC2034,SC2154

# Tests for env/example/claude/setup.sh
#
# The script installs system packages and writes under /usr/local, so only the block that
# links the mise shims and sets up the prek hooks runs here, with prek and git mocked.
#
# Use cases:
# - shims are linked into ~/.local/bin, replacing old links and keeping real files
# - no shims creates no link
# - the prek hooks are installed and set as the system-wide hooks path
# - a failing prek stops the script before the hooks path is set

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    # shellcheck disable=SC1091
    source "$(bats_support_dir)/shell_tool_mock.bash"
    export HOME="${BATS_TEST_TMPDIR}/home"
    SHIMS="${HOME}/.local/share/mise/shims"
    BIN="${HOME}/.local/bin"
    CALLS="${BATS_TEST_TMPDIR}/calls"
    export CALLS
    mkdir -p "${SHIMS}" "${BIN}"
    : > "${CALLS}"
    mock_shell_tool_setup
    echo -e '#!/usr/bin/env bash\necho "prek $*" >> "${CALLS}"' | mock_tool_write prek
    echo -e '#!/usr/bin/env bash\necho "git $*" >> "${CALLS}"' | mock_tool_write git

    BLOCK="${BATS_TEST_TMPDIR}/block.sh"
    {
        echo 'set -euo pipefail'
        sed -n '/# Expose mise tools/,/git config --system core.hooksPath/p' \
            "$(bats_workspace_root)/env/example/claude/setup.sh"
    } > "${BLOCK}"
}

@test "shims are linked, old links are replaced and real files are kept" {
    touch "${SHIMS}/new" "${SHIMS}/relinked" "${SHIMS}/kept"
    ln -s /nonexistent "${BIN}/relinked"
    echo real > "${BIN}/kept"

    run bash "${BLOCK}"

    [ "$status" -eq 0 ]
    [ "$(readlink "${BIN}/new")" = "${SHIMS}/new" ]
    [ "$(readlink "${BIN}/relinked")" = "${SHIMS}/relinked" ]
    [ ! -L "${BIN}/kept" ]
    [ "$(cat "${BIN}/kept")" = "real" ]
}

@test "no shims creates no link" {
    run bash "${BLOCK}"

    [ "$status" -eq 0 ]
    [ -z "$(ls -A "${BIN}")" ]
}

@test "prek hooks become the system-wide hooks path" {
    run bash "${BLOCK}"

    [ "$status" -eq 0 ]
    [ "$(sed -n 1p "${CALLS}")" = "prek util init-template-dir -t pre-commit /usr/local/share/prek-git" ]
    [ "$(sed -n 2p "${CALLS}")" = "git config --system core.hooksPath /usr/local/share/prek-git/hooks" ]
}

@test "a failing prek leaves the hooks path unset" {
    echo -e '#!/usr/bin/env bash\nexit 1' | mock_tool_write prek

    run bash "${BLOCK}"

    [ "$status" -ne 0 ]
    [ ! -s "${CALLS}" ]
}
