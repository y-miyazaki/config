#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/os/mac/lib/settings_backup.sh
#
# Use cases:
# - backup_setting records the first value only, with its type, and marks unset keys as absent
# - restore_backup writes saved values back and removes the backup
# - restore_backup keeps the backup and fails when a value cannot be restored
# - normalize_value matches the form `defaults read` prints

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    # shellcheck disable=SC1091
    source "$(bats_support_dir)/shell_tool_mock.bash"
    # shellcheck disable=SC1091
    source "$(bats_workspace_root)/scripts/self/os/mac/lib/settings_backup.sh"
    export FAKE="${BATS_TEST_TMPDIR}/fake"
    mkdir -p "${FAKE}"
    BACKUP_FILE="${BATS_TEST_TMPDIR}/backup.tsv"
    mock_shell_tool_setup
    echo -e '#!/usr/bin/env bash\nexit 0' | mock_tool_write killall
    mock_tool_write defaults << 'MOCK'
#!/usr/bin/env bash
f="${FAKE}/$2.$3"
case $1 in
    read) [[ -f $f ]] && cut -d' ' -f2- "$f" ;;
    read-type) echo "Type is $(cut -d' ' -f1 "$f")" ;;
    write)
        [[ -z ${WRITE_FAILS:-} ]] || exit 1
        echo "${4#-} $5" > "$f"
        ;;
    delete) rm "$f" ;;
esac
MOCK
}

teardown() {
    mock_shell_tool_teardown
}

@test "backup_setting keeps the first value and marks unset keys as absent" {
    echo "boolean 1" > "${FAKE}/d.flag"
    backup_setting d flag
    echo "boolean 0" > "${FAKE}/d.flag"
    backup_setting d flag
    backup_setting d unset
    [ "$(cat "${BACKUP_FILE}")" = "$(printf 'd\tflag\tbool\ttrue\nd\tunset\tabsent\t-')" ]
}

@test "normalize_value converts booleans only" {
    [ "$(normalize_value true)" = 1 ]
    [ "$(normalize_value false)" = 0 ]
    [ "$(normalize_value scale)" = scale ]
}

@test "restore_backup keeps the backup when a value cannot be written" {
    printf 'd\tsize\tint\t6\n' > "${BACKUP_FILE}"
    WRITE_FAILS=1 run restore_backup note
    [ "$status" -eq 1 ]
    [ -f "${BACKUP_FILE}" ]
}

@test "restore_backup writes values back and removes the backup" {
    echo "int 2" > "${FAKE}/d.size"
    echo "bool 1" > "${FAKE}/d.added"
    printf 'd\tsize\tint\t6\nd\tadded\tabsent\t-\n' > "${BACKUP_FILE}"
    run restore_backup note
    [ "$status" -eq 0 ]
    [ "$(cat "${FAKE}/d.size")" = "int 6" ]
    [ ! -e "${FAKE}/d.added" ]
    [ ! -e "${BACKUP_FILE}" ]
}
