#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/os/mac/setup_settings.sh
#
# Use cases:
# - check reports differences without writing anything
# - apply writes the differing settings once and is safe to run twice
# - apply creates the Cursor keybindings only when the file does not exist
# - restore puts the saved values back and succeeds again without a backup
# - apps installs from BREWFILE and fails without Homebrew or the file
# - unknown options and a non-macOS system stop with a non-zero status; --help exits 0

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    # shellcheck disable=SC1091
    source "$(bats_support_dir)/shell_tool_mock.bash"
    SCRIPT="$(bats_workspace_root)/scripts/self/os/mac/setup_settings.sh"
    export HOME="${BATS_TEST_TMPDIR}/home"
    export XDG_STATE_HOME="${BATS_TEST_TMPDIR}/state"
    export FAKE="${BATS_TEST_TMPDIR}/fake"
    mkdir -p "${HOME}" "${FAKE}/defaults"
    : > "${FAKE}/calls"
    KEYBINDINGS="${HOME}/Library/Application Support/Cursor/User/keybindings.json"
    mock_shell_tool_setup
    echo -e '#!/usr/bin/env bash\necho Darwin' | mock_tool_write uname
    echo -e '#!/usr/bin/env bash\nexit 0' | mock_tool_write killall
    mock_tool_write defaults << 'EOF'
#!/usr/bin/env bash
f="${FAKE}/defaults/$2.$3"
case $1 in
    read) [[ -f $f ]] && cut -d' ' -f2- "$f" ;;
    read-type) echo "Type is $(cut -d' ' -f1 "$f")" ;;
    write)
        t=${4#-} v=$5
        if [[ $t == bool ]]; then
            t=boolean
            [[ $v == true ]] && v=1 || v=0
        fi
        [[ $t == int ]] && t=integer
        echo "write $3" >> "${FAKE}/calls"
        echo "$t $v" > "$f"
        ;;
    delete) rm "$f" ;;
esac
EOF
    echo -e '#!/usr/bin/env bash\necho "brew $*" >> "${FAKE}/calls"' | mock_tool_write brew
    export BREWFILE="${BATS_TEST_TMPDIR}/Brewfile"
    echo 'brew "example"' > "${BREWFILE}"
}

teardown() {
    mock_shell_tool_teardown
}

@test "apply keeps an existing Cursor keybindings file" {
    mkdir -p "${KEYBINDINGS%/*}"
    echo '[]' > "${KEYBINDINGS}"
    run /bin/bash "${SCRIPT}" apply
    [ "$status" -eq 0 ]
    [ "$(cat "${KEYBINDINGS}")" = "[]" ]
    [[ $output == *"手動で追記してください"* ]]
}

@test "apply that only creates the Cursor keybindings does not report nothing to change" {
    run /bin/bash "${SCRIPT}" apply
    rm "${KEYBINDINGS}"
    run /bin/bash "${SCRIPT}" apply
    [ "$status" -eq 0 ]
    [[ $output == *"作成: "* ]]
    [[ $output != *"変更対象はありませんでした"* ]]
}

@test "apply writes the settings once and nothing on the second run" {
    run /bin/bash "${SCRIPT}" apply
    [ "$status" -eq 0 ]
    [ -f "${KEYBINDINGS}" ]
    : > "${FAKE}/calls"
    run /bin/bash "${SCRIPT}" apply
    [ "$status" -eq 0 ]
    [ ! -s "${FAKE}/calls" ]
    run /bin/bash "${SCRIPT}" check
    [[ $output == *"相違: 0 件"* ]]
}

@test "apps fails without Homebrew" {
    # the script appends the Homebrew directories to PATH, so this only holds where neither has brew
    [[ ! -x /opt/homebrew/bin/brew && ! -x /usr/local/bin/brew ]] || skip "Homebrew is installed"
    rm "${SHELL_TOOL_MOCK_DIR}/brew"
    PATH="${SHELL_TOOL_MOCK_DIR}:/usr/bin:/bin" run /bin/bash "${SCRIPT}" apps
    [ "$status" -eq 1 ]
}

@test "apps fails without a Brewfile" {
    rm "${BREWFILE}"
    run /bin/bash "${SCRIPT}" apps
    [ "$status" -eq 1 ]
    [ ! -s "${FAKE}/calls" ]
}

@test "apps installs from the Brewfile without upgrading" {
    run /bin/bash "${SCRIPT}" apps
    [ "$status" -eq 0 ]
    grep -qx "brew bundle install --no-upgrade --file=${BREWFILE}" "${FAKE}/calls"
}

@test "check reports differences without writing" {
    run /bin/bash "${SCRIPT}" check
    [ "$status" -eq 0 ]
    [[ $output == *"相違  NSGlobalDomain KeyRepeat"* ]]
    [[ $output != *"command not found"* ]]
    [ ! -s "${FAKE}/calls" ]
}

@test "help exits 0 and an unknown option exits 1" {
    run /bin/bash "${SCRIPT}" --help
    [ "$status" -eq 0 ]
    run /bin/bash "${SCRIPT}" --nope
    [ "$status" -eq 1 ]
}

@test "restore puts the saved values back and succeeds again without a backup" {
    echo "integer 6" > "${FAKE}/defaults/NSGlobalDomain.KeyRepeat"
    cp -R "${FAKE}/defaults" "${BATS_TEST_TMPDIR}/original"
    run /bin/bash "${SCRIPT}" apply
    [ "$status" -eq 0 ]
    run /bin/bash "${SCRIPT}" restore
    [ "$status" -eq 0 ]
    diff -r "${BATS_TEST_TMPDIR}/original" "${FAKE}/defaults"
    run /bin/bash "${SCRIPT}" restore
    [ "$status" -eq 0 ]
}

@test "settings are not written on a non-macOS system" {
    echo -e '#!/usr/bin/env bash\necho Linux' | mock_tool_write uname
    run /bin/bash "${SCRIPT}" apply
    [ "$status" -eq 1 ]
    [ ! -s "${FAKE}/calls" ]
}
