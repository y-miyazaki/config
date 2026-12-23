#!/usr/bin/env bats

# Tests for .github/actions/git-commit-push/lib/run.sh
#
# Use cases:
# - commits only the given path and pushes it
# - commits untracked files when the path is the whole checkout
# - makes no commit when nothing changed
# - rebases and retries when another push came first, keeping both commits
# - fails without a force push when the rebase conflicts

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_SCRIPT="$(bats_workspace_root)/.github/actions/git-commit-push/lib/run.sh"

setup() {
    export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
    export COMMIT_MESSAGE="chore: update lock" COMMIT_PATH="a.lock" PUSH_BRANCH="main"
    ORIGIN="${BATS_TEST_TMPDIR}/origin.git"
    WORK="${BATS_TEST_TMPDIR}/work"
    git init -q --bare -b main "${ORIGIN}"
    git clone -q "${ORIGIN}" "${WORK}" 2> /dev/null
    echo one > "${WORK}/a.lock"
    git -C "${WORK}" add -A
    git -C "${WORK}" commit -q -m init
    git -C "${WORK}" push -q origin HEAD:main
}

# Push a commit to origin/main from a second clone; $1 file, $2 content
push_from_other_clone() {
    git clone -q "${ORIGIN}" "${BATS_TEST_TMPDIR}/other"
    echo "$2" > "${BATS_TEST_TMPDIR}/other/$1"
    git -C "${BATS_TEST_TMPDIR}/other" add -A
    git -C "${BATS_TEST_TMPDIR}/other" commit -q -m other
    git -C "${BATS_TEST_TMPDIR}/other" push -q origin HEAD:main
}

@test "run commits only the given path" {
    echo two > "${WORK}/a.lock"
    echo x > "${WORK}/b.txt"
    run bash -c "cd '${WORK}' && bash '${TARGET_SCRIPT}'"
    [ "$status" -eq 0 ]
    [ "$(git -C "${ORIGIN}" show main:a.lock)" = "two" ]
    run git -C "${ORIGIN}" cat-file -e main:b.txt
    [ "$status" -ne 0 ]
}

@test "run commits untracked files when the path is the whole checkout" {
    echo x > "${WORK}/b.txt"
    COMMIT_PATH="." run bash -c "cd '${WORK}' && bash '${TARGET_SCRIPT}'"
    [ "$status" -eq 0 ]
    [ "$(git -C "${ORIGIN}" show main:b.txt)" = "x" ]
}

@test "run fails without a force push when the rebase conflicts" {
    push_from_other_clone a.lock other
    echo two > "${WORK}/a.lock"
    run bash -c "cd '${WORK}' && bash '${TARGET_SCRIPT}'"
    [ "$status" -ne 0 ]
    [ "$(git -C "${ORIGIN}" show main:a.lock)" = "other" ]
}

@test "run makes no commit when nothing changed" {
    local before
    before="$(git -C "${ORIGIN}" rev-parse main)"
    run bash -c "cd '${WORK}' && bash '${TARGET_SCRIPT}'"
    [ "$status" -eq 0 ]
    [ "$(git -C "${ORIGIN}" rev-parse main)" = "${before}" ]
}

@test "run rebases and retries when another push came first" {
    push_from_other_clone c.txt other
    echo two > "${WORK}/a.lock"
    run bash -c "cd '${WORK}' && bash '${TARGET_SCRIPT}'"
    [ "$status" -eq 0 ]
    [ "$(git -C "${ORIGIN}" show main:a.lock)" = "two" ]
    [ "$(git -C "${ORIGIN}" show main:c.txt)" = "other" ]
}
