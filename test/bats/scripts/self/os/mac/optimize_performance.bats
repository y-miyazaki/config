#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/os/mac/optimize_performance.sh
#
# Use cases:
# - apply writes only values that differ, keeps the first backup, and is safe to run twice
# - apply leaves a setting unchanged when its current value cannot be backed up
# - restore puts the saved values back and succeeds again without a backup
# - cleanup deletes only containers and images older than DOCKER_KEEP_DAYS
# - cleanup deletes nothing with --dry-run or without confirmation
# - cleanup deletes no Docker resource when Docker state cannot be read or DOCKER_KEEP_DAYS is invalid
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
    SCRIPT="$(bats_workspace_root)/scripts/self/os/mac/optimize_performance.sh"
    export HOME="${BATS_TEST_TMPDIR}/home"
    export XDG_STATE_HOME="${BATS_TEST_TMPDIR}/state"
    export FAKE="${BATS_TEST_TMPDIR}/fake"
    mkdir -p "${HOME}" "${FAKE}/defaults"
    : > "${FAKE}/calls"
    BACKUP="${XDG_STATE_HOME}/mac_speedup/backup.tsv"
    mock_shell_tool_setup
    mock_commands
}

teardown() {
    mock_shell_tool_teardown
}

# Every command the script can call is mocked: a real tool must never run from this suite.
mock_commands() {
    local name
    for name in brew npm pip3 uv pre-commit mise killall; do
        printf '#!/usr/bin/env bash\necho "%s $*" >> "${FAKE}/calls"\n' "${name}" | mock_tool_write "${name}"
    done
    echo -e '#!/usr/bin/env bash\necho Darwin' | mock_tool_write uname
    echo -e '#!/usr/bin/env bash\necho 2026-01-01T00:00:00' | mock_tool_write date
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
        echo "write $3" >> "${FAKE}/calls"
        echo "$t $v" > "$f"
        ;;
    delete) rm "$f" ;;
esac
EOF
    # containers: "<id> <status> <finished> <created> <image>"; images: "<id> <tagged>"
    mock_tool_write docker << 'EOF'
#!/usr/bin/env bash
a="$*"
case "$a" in
    info) ;;
    "ps -aq --filter"*) [[ -z ${DOCKER_PS_FAILS:-} ]] && awk '$2 != "running" {print $1}' "${FAKE}/containers" ;;
    "ps -aq --no-trunc") awk '{print $1}' "${FAKE}/containers" ;;
    "inspect --format {{.State.FinishedAt}} {{.Created}} "*) awk -v i="${a##* }" '$1 == i {print $3, $4}' "${FAKE}/containers" ;;
    "inspect --format {{.Image}} "*) awk -v i="${a##* }" '$1 == i {print $5}' "${FAKE}/containers" ;;
    "images -q --no-trunc") awk '{print $1}' "${FAKE}/images" ;;
    "image inspect --format {{.Metadata.LastTagTime}} "*) awk -v i="${a##* }" '$1 == i {sub(/^[^ ]+ /, ""); print}' "${FAKE}/images" ;;
    "image inspect --format {{join .RepoTags"*) [[ ${a##* } != img_a ]] || echo "app:latest app:v1" ;;
    rm\ *) [[ -n ${DOCKER_RM_FAILS:-} ]] && exit 1
        shift
        for id in "$@"; do grep -v "^${id} " "${FAKE}/containers" > "${FAKE}/rest" && mv "${FAKE}/rest" "${FAKE}/containers"; done
        echo "docker $a" >> "${FAKE}/calls" ;;
    rmi\ * | "builder prune"*) echo "docker $a" >> "${FAKE}/calls" ;;
esac
EOF
}

# old: before the mocked cutoff (2026-01-01), new: after it.
# Image times use the format `docker image inspect` prints, container times are RFC 3339.
docker_fixture() {
    local old=2025-01-01T00:00:00Z new=2026-06-01T00:00:00Z zero=0001-01-01T00:00:00Z
    printf '%s\n' "oldexit exited ${old} ${old} img_a" "newexit exited ${new} ${old} img_b" \
        "oldrun running ${old} ${old} img_c" "neverrun created ${zero} ${old} img_d" > "${FAKE}/containers"
    local tagged_old="2025-01-01 00:00:00.5 +0000 UTC" tagged_new="2026-06-01 00:00:00.5 +0000 UTC"
    printf '%s\n' "img_a ${tagged_old}" "img_b ${tagged_old}" "img_c ${tagged_old}" "img_d ${tagged_old}" \
        "img_new ${tagged_new}" "img_unused ${tagged_old}" > "${FAKE}/images"
}

@test "apply keeps the first backup and writes nothing on the second run" {
    run /bin/bash "${SCRIPT}" apply common
    [ "$status" -eq 0 ]
    cp "${BACKUP}" "${BATS_TEST_TMPDIR}/first"
    : > "${FAKE}/calls"
    run /bin/bash "${SCRIPT}" apply common
    [ "$status" -eq 0 ]
    [ ! -s "${FAKE}/calls" ]
    cmp "${BACKUP}" "${BATS_TEST_TMPDIR}/first"
}

@test "apply leaves settings unchanged when the backup cannot be written" {
    : > "${BATS_TEST_TMPDIR}/not_a_dir"
    XDG_STATE_HOME="${BATS_TEST_TMPDIR}/not_a_dir" run /bin/bash "${SCRIPT}" apply common
    [ "$status" -eq 1 ]
    run grep -q '^write' "${FAKE}/calls"
    [ "$status" -ne 0 ]
}

@test "cleanup deletes no docker resource when container state cannot be read" {
    docker_fixture
    DOCKER_PS_FAILS=1 run /bin/bash "${SCRIPT}" cleanup local --yes
    [ "$status" -eq 1 ]
    run grep -qE '^docker (rm|rmi|builder)' "${FAKE}/calls"
    [ "$status" -ne 0 ]
}

@test "cleanup deletes only containers and images older than the cutoff" {
    docker_fixture
    run /bin/bash "${SCRIPT}" cleanup local --yes
    [ "$status" -eq 0 ]
    grep -qx 'docker rm oldexit neverrun' "${FAKE}/calls"
    grep -qx 'docker rmi app:latest app:v1 img_d img_unused' "${FAKE}/calls"
}

@test "cleanup keeps an image tagged later on the cutoff day or in another time zone" {
    docker_fixture
    printf '%s\n' "img_boundary 2026-01-01 12:00:00.5 +0000 UTC" "img_zone 2025-01-01 00:00:00 +0900 JST" >> "${FAKE}/images"
    run /bin/bash "${SCRIPT}" cleanup local --yes
    [ "$status" -eq 0 ]
    run grep -E 'img_boundary|img_zone' "${FAKE}/calls"
    [ "$status" -ne 0 ]
}

@test "cleanup keeps the images of containers that could not be removed" {
    docker_fixture
    DOCKER_RM_FAILS=1 run /bin/bash "${SCRIPT}" cleanup local --yes
    [ "$status" -eq 1 ]
    grep -qx 'docker rmi img_unused' "${FAKE}/calls"
}

@test "cleanup rejects a DOCKER_KEEP_DAYS of zero" {
    docker_fixture
    DOCKER_KEEP_DAYS=0 run /bin/bash "${SCRIPT}" cleanup local --yes
    [ "$status" -eq 1 ]
    run grep -qE '^docker (rm|rmi|builder)' "${FAKE}/calls"
    [ "$status" -ne 0 ]
}

@test "cleanup with --dry-run runs no deleting command" {
    docker_fixture
    run /bin/bash "${SCRIPT}" cleanup --dry-run
    [ "$status" -eq 0 ]
    [ ! -s "${FAKE}/calls" ]
    [[ $output == *"docker rm oldexit neverrun"* ]]
}

@test "cleanup without confirmation runs no deleting command" {
    docker_fixture
    run /bin/bash "${SCRIPT}" cleanup < /dev/null
    [ "$status" -eq 0 ]
    [ ! -s "${FAKE}/calls" ]
}

@test "help exits 0 and an unknown option exits 1" {
    run /bin/bash "${SCRIPT}" --help
    [ "$status" -eq 0 ]
    run /bin/bash "${SCRIPT}" --nope
    [ "$status" -eq 1 ]
}

@test "restore puts the saved values back and succeeds again without a backup" {
    echo "boolean 1" > "${FAKE}/defaults/com.apple.dock.launchanim"
    cp -R "${FAKE}/defaults" "${BATS_TEST_TMPDIR}/original"
    run /bin/bash "${SCRIPT}" apply common
    [ "$status" -eq 0 ]
    run /bin/bash "${SCRIPT}" restore common
    [ "$status" -eq 0 ]
    diff -r "${BATS_TEST_TMPDIR}/original" "${FAKE}/defaults"
    run /bin/bash "${SCRIPT}" restore common
    [ "$status" -eq 0 ]
}

@test "status-changing commands stop on a non-macOS system" {
    echo -e '#!/usr/bin/env bash\necho Linux' | mock_tool_write uname
    run /bin/bash "${SCRIPT}" apply
    [ "$status" -eq 1 ]
    [ ! -s "${FAKE}/calls" ]
}
