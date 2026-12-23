#!/usr/bin/env bats
# shellcheck disable=SC2016

# Tests for .github/actions/lib/loop/state_snapshot.sh
#
# Use cases:
# - state_snapshot_check_state accepts absent, empty and valid state and rejects a corrupt file
# - state_snapshot_from_branch copies files from origin/<state_branch>, not from the checked-out tree
# - state_snapshot_from_branch copies several files with one fetch
# - state_snapshot_from_branch leaves a destination absent when the branch has no such file
# - state_snapshot_from_branch rejects an invalid branch name and odd file/destination pairs
# - state_snapshot_from_branch leaves files absent when the state branch does not exist yet
# - state_snapshot_from_branch fails closed when the fetch fails while the branch exists
# - state_snapshot_paths trims a comma-separated list, drops empty items and fails on an unsafe path
# - state_snapshot_materialize writes the state branch copies under a root and removes paths the branch does not have
# - state_snapshot_materialize refuses to write through a symlinked directory under the root
# - state_snapshot_materialize refuses a regular file where a parent directory belongs, leaving nothing half written
# - state_snapshot_materialize replaces a directory a target committed at a state path with the state branch file
# - without an origin remote, a destination that is the source file itself is kept

bats_require_minimum_version 1.5.0

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/_all.sh"
    SNAP_BARE="${BATS_TEST_TMPDIR}/origin.git"
    SNAP_WORK="${BATS_TEST_TMPDIR}/work"
    git init -q --bare -b main "${SNAP_BARE}"
    git clone -q "${SNAP_BARE}" "${SNAP_WORK}" 2> /dev/null
    git -C "${SNAP_WORK}" config user.email "t@example.com"
    git -C "${SNAP_WORK}" config user.name "t"
    git -C "${SNAP_WORK}" checkout -q -b main
    mkdir -p "${SNAP_WORK}/.loop"
    printf '{"targets":{"pull_request:7":{"consecutive_failures":0}}}\n' > "${SNAP_WORK}/.loop/state-x.json"
    printf 'old log\n' > "${SNAP_WORK}/.loop/loop-run-log.md"
    git -C "${SNAP_WORK}" add -A
    git -C "${SNAP_WORK}" commit -q -m "init"
    git -C "${SNAP_WORK}" push -q origin main
    git -C "${SNAP_WORK}" checkout -q -b feature/pr-head
    # The authoritative state advances on main after the PR head forked.
    git -C "${SNAP_WORK}" checkout -q main
    printf '{"targets":{"pull_request:7":{"consecutive_failures":3}}}\n' > "${SNAP_WORK}/.loop/state-x.json"
    printf 'new log\n' > "${SNAP_WORK}/.loop/loop-run-log.md"
    git -C "${SNAP_WORK}" commit -q -am "state"
    git -C "${SNAP_WORK}" push -q origin main
    git -C "${SNAP_WORK}" checkout -q feature/pr-head
    cd "${SNAP_WORK}" || return 1
}

@test "state_snapshot_from_branch copies files from origin state branch, not from the checked-out tree" {
    run state_snapshot_from_branch main ".loop/state-x.json" "${BATS_TEST_TMPDIR}/snap.json"
    [ "$status" -eq 0 ]
    [ "$(jq -r '.targets["pull_request:7"].consecutive_failures' "${BATS_TEST_TMPDIR}/snap.json")" = "3" ]
    # The stale tracked copy on the PR head is untouched and not what was read.
    [ "$(jq -r '.targets["pull_request:7"].consecutive_failures' .loop/state-x.json)" = "0" ]
}

@test "state_snapshot_from_branch copies several files with one fetch" {
    local bin="${BATS_TEST_TMPDIR}/bin" count_file="${BATS_TEST_TMPDIR}/fetches"
    mkdir -p "${bin}"
    printf '#!/bin/bash\nif [[ $1 == fetch ]]; then echo x >> "%s"; fi\nexec %s "$@"\n' "${count_file}" "$(command -v git)" > "${bin}/git"
    chmod +x "${bin}/git"
    PATH="${bin}:${PATH}" run state_snapshot_from_branch main \
        ".loop/state-x.json" "${BATS_TEST_TMPDIR}/s.json" \
        ".loop/loop-run-log.md" "${BATS_TEST_TMPDIR}/l.md"
    [ "$status" -eq 0 ]
    [ "$(cat "${BATS_TEST_TMPDIR}/l.md")" = "new log" ]
    [ "$(wc -l < "${count_file}")" -eq 1 ]
}

@test "state_snapshot_from_branch leaves a destination absent when the branch has no such file" {
    : > "${BATS_TEST_TMPDIR}/snap.json"
    run state_snapshot_from_branch main ".loop/state-missing.json" "${BATS_TEST_TMPDIR}/snap.json"
    [ "$status" -eq 0 ]
    [ ! -e "${BATS_TEST_TMPDIR}/snap.json" ]
}

@test "state_snapshot_from_branch rejects an invalid branch name and odd file/destination pairs" {
    run state_snapshot_from_branch "--upload-pack=x" ".loop/state-x.json" "${BATS_TEST_TMPDIR}/snap.json"
    [ "$status" -eq 1 ]
    [[ $output == *"Invalid state branch"* ]]
    run state_snapshot_from_branch main ".loop/state-x.json"
    [ "$status" -eq 1 ]
    [[ $output == *"pairs"* ]]
}

@test "state_snapshot_from_branch leaves files absent when the state branch does not exist yet" {
    : > "${BATS_TEST_TMPDIR}/snap.json"
    run state_snapshot_from_branch no-such-branch ".loop/state-x.json" "${BATS_TEST_TMPDIR}/snap.json"
    [ "$status" -eq 0 ]
    [ ! -e "${BATS_TEST_TMPDIR}/snap.json" ]
}

@test "state_snapshot_from_branch fails closed when the fetch fails while the branch exists" {
    local bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${bin}"
    printf '#!/bin/bash\nif [[ $1 == fetch ]]; then exit 1; fi\nexec %s "$@"\n' "$(command -v git)" > "${bin}/git"
    chmod +x "${bin}/git"
    PATH="${bin}:${PATH}" run state_snapshot_from_branch main ".loop/state-x.json" "${BATS_TEST_TMPDIR}/snap.json"
    [ "$status" -eq 1 ]
    [[ $output == *"state cannot be read"* ]]
    [ ! -e "${BATS_TEST_TMPDIR}/snap.json" ]
}

@test "state_snapshot_paths trims a comma-separated list and fails on an unsafe path" {
    run state_snapshot_paths " .loop/a.json , ,ledger.json"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = ".loop/a.json" ]
    [ "${lines[1]}" = "ledger.json" ]
    [ "${#lines[@]}" -eq 2 ]
    run state_snapshot_paths ""
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    run state_snapshot_paths ".loop/a.json,../b.json"
    [ "$status" -eq 1 ]
    [[ $output == *"../b.json"* ]]
}

@test "state_snapshot_materialize writes the state branch copies under a root and removes the rest" {
    local root="${BATS_TEST_TMPDIR}/tree"
    mkdir -p "${root}/.loop"
    printf 'pr copy\n' > "${root}/.loop/state-x.json"
    printf 'pr only\n' > "${root}/.loop/state-missing.json"
    run state_snapshot_materialize main "${root}" ".loop/state-x.json" ".loop/state-missing.json" "deep/new/ledger.json"
    [ "$status" -eq 0 ]
    [ "$(jq -r '.targets["pull_request:7"].consecutive_failures' "${root}/.loop/state-x.json")" = "3" ]
    [ ! -e "${root}/.loop/state-missing.json" ]
    [ ! -e "${root}/deep/new/ledger.json" ]
}

@test "state_snapshot_materialize refuses to write through a symlinked directory under the root" {
    local root="${BATS_TEST_TMPDIR}/tree" outside="${BATS_TEST_TMPDIR}/outside"
    mkdir -p "${root}" "${outside}"
    printf 'keep\n' > "${outside}/state-x.json"
    ln -s "${outside}" "${root}/.loop"
    run state_snapshot_materialize main "${root}" ".loop/state-x.json"
    [ "$status" -eq 1 ]
    [[ $output == *"symlink"* ]]
    [ "$(cat "${outside}/state-x.json")" = "keep" ]
}

@test "state_snapshot_materialize refuses a regular file where a parent directory belongs" {
    local root="${BATS_TEST_TMPDIR}/tree"
    mkdir -p "${root}"
    printf 'forged\n' > "${root}/.loop"
    run --separate-stderr state_snapshot_materialize main "${root}" ".loop/state-x.json"
    [ "$status" -eq 1 ]
    [[ $stderr == *"not a directory"* ]]
    [ "$(cat "${root}/.loop")" = "forged" ]
}

@test "without an origin remote a destination that is the source file itself is kept" {
    git remote remove origin
    printf 'local ledger\n' > .loop/ledger.json
    run state_snapshot_materialize main "." ".loop/ledger.json"
    [ "$status" -eq 0 ]
    [ "$(cat .loop/ledger.json)" = "local ledger" ]
}

@test "state_snapshot_materialize replaces a directory committed at a state path with the state branch file" {
    local root="${BATS_TEST_TMPDIR}/tree"
    mkdir -p "${root}/.loop/state-x.json"
    printf 'forged\n' > "${root}/.loop/state-x.json/inner"
    run state_snapshot_materialize main "${root}" ".loop/state-x.json"
    [ "$status" -eq 0 ]
    [ -f "${root}/.loop/state-x.json" ]
    [ "$(jq -r '.targets["pull_request:7"].consecutive_failures' "${root}/.loop/state-x.json")" = "3" ]
}

@test "state_snapshot_check_state accepts absent, empty and valid state and rejects every other shape" {
    local content file="${BATS_TEST_TMPDIR}/state.json"
    run state_snapshot_check_state "${BATS_TEST_TMPDIR}/absent.json" "s"
    [ "$status" -eq 0 ]
    for content in '' '{}' '{"last_sha":"a"}' '{"targets":{}}'; do
        printf '%s' "${content}" > "${file}"
        run state_snapshot_check_state "${file}" "s"
        [ "$status" -eq 0 ]
    done
    for content in '{"targets":{"a":' '[]' '{"targets":[]}' '{"targets":false}' '{} {}'; do
        printf '%s' "${content}" > "${file}"
        run state_snapshot_check_state "${file}" "s"
        [ "$status" -eq 1 ]
    done
}
