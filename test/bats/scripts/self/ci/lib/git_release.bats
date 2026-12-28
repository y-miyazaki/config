#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/self/ci/lib/git_release.sh
#
# Use cases:
# - rebase_onto_origin does nothing on a detached HEAD or a branch without an origin ref
# - rebase_onto_origin replays local commits onto origin and keeps uncommitted changes
# - a conflicting rebase is aborted and reported after GIT_RETRY_ATTEMPTS attempts (default 3)
# - a transient rebase failure is retried after GIT_RETRY_DELAY seconds (default 1)

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_LIB="$(bats_workspace_root)/scripts/self/ci/lib/git_release.sh"

setup() {
    unset GIT_RETRY_ATTEMPTS GIT_RETRY_DELAY
    git_test_repo_setup
    git_test_repo_git symbolic-ref HEAD refs/heads/main
    printf 'base\n' > "${GIT_TEST_REPO}/base.txt"
    bats_git_commit "${GIT_TEST_REPO}" "base"
}

# Point origin/main at a commit that writes $2 to $1, then return main to where it was
advance_origin_main() {
    local start
    start="$(git_test_repo_git rev-parse HEAD)"
    printf '%s\n' "$2" > "${GIT_TEST_REPO}/$1"
    bats_git_commit "${GIT_TEST_REPO}" "origin: $1"
    git_test_repo_git update-ref refs/remotes/origin/main HEAD
    git_test_repo_git reset -q --hard "${start}"
}

# Commit $2 into $1 on the local branch
commit_local() {
    printf '%s\n' "$2" > "${GIT_TEST_REPO}/$1"
    bats_git_commit "${GIT_TEST_REPO}" "local: $1"
}

# Replace git and sleep: the first $1 non-abort rebases fail, sleep only records its argument
install_shims() {
    local real_git
    real_git="$(command -v git)"
    mkdir -p "${BATS_TEST_TMPDIR}/shim"
    cat > "${BATS_TEST_TMPDIR}/shim/git" << EOF
#!/usr/bin/env bash
if [[ \$1 == rebase && \$2 != --abort ]]; then
    echo x >> '${BATS_TEST_TMPDIR}/rebases'
    [[ \$(wc -l < '${BATS_TEST_TMPDIR}/rebases') -le $1 ]] && exit 1
fi
exec '${real_git}' "\$@"
EOF
    cat > "${BATS_TEST_TMPDIR}/shim/sleep" << EOF
#!/usr/bin/env bash
echo "\$1" >> '${BATS_TEST_TMPDIR}/sleeps'
EOF
    chmod +x "${BATS_TEST_TMPDIR}/shim/git" "${BATS_TEST_TMPDIR}/shim/sleep"
}

# Run rebase_onto_origin in the test repository; $1 optional env assignments
run_rebase() {
    git_test_repo_run "${1:-} PATH='${BATS_TEST_TMPDIR}/shim':\$PATH bash -c 'source \"${TARGET_LIB}\" && rebase_onto_origin'"
}

@test "rebase_onto_origin aborts a conflicting rebase and fails after three attempts by default" {
    advance_origin_main clash.txt remote
    commit_local clash.txt local
    local head_before
    head_before="$(git_test_repo_git rev-parse HEAD)"
    install_shims 0

    run_rebase
    [ "$status" -eq 1 ]
    [[ $output == *"rebase origin/main failed"* ]]
    [ "$(wc -l < "${BATS_TEST_TMPDIR}/rebases")" -eq 3 ]
    [ "$(cat "${BATS_TEST_TMPDIR}/sleeps")" = $'1\n1' ]
    [ "$(git_test_repo_git rev-parse HEAD)" = "${head_before}" ]
    [ "$(git_test_repo_git symbolic-ref --short HEAD)" = "main" ]
    [ ! -d "${GIT_TEST_REPO}/.git/rebase-merge" ]
}

@test "rebase_onto_origin does nothing on a detached HEAD" {
    advance_origin_main remote.txt remote
    git_test_repo_git checkout -q --detach
    local head_before
    head_before="$(git_test_repo_git rev-parse HEAD)"

    run_rebase
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [ "$(git_test_repo_git rev-parse HEAD)" = "${head_before}" ]
}

@test "rebase_onto_origin does nothing when the branch has no origin ref" {
    local head_before
    head_before="$(git_test_repo_git rev-parse HEAD)"

    run_rebase
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    [ "$(git_test_repo_git rev-parse HEAD)" = "${head_before}" ]
}

@test "rebase_onto_origin fails on the first attempt when GIT_RETRY_ATTEMPTS is 1" {
    advance_origin_main remote.txt remote
    install_shims 1

    run_rebase "GIT_RETRY_ATTEMPTS=1"
    [ "$status" -eq 1 ]
    [ "$(wc -l < "${BATS_TEST_TMPDIR}/rebases")" -eq 1 ]
    [ ! -e "${BATS_TEST_TMPDIR}/sleeps" ]
}

@test "rebase_onto_origin replays local commits onto origin and keeps uncommitted changes" {
    advance_origin_main remote.txt remote
    commit_local local.txt local
    printf 'dirty\n' >> "${GIT_TEST_REPO}/base.txt"

    run_rebase
    [ "$status" -eq 0 ]
    [[ $output == *"rebase onto origin/main"* ]]
    [ "$(git_test_repo_git rev-parse HEAD~1)" = "$(git_test_repo_git rev-parse refs/remotes/origin/main)" ]
    [ "$(git_test_repo_git log -1 --format=%s)" = "local: local.txt" ]
    [ "$(cat "${GIT_TEST_REPO}/base.txt")" = $'base\ndirty' ]
}

@test "rebase_onto_origin retries a transient failure after GIT_RETRY_DELAY seconds" {
    advance_origin_main remote.txt remote
    install_shims 1

    run_rebase "GIT_RETRY_DELAY=7"
    [ "$status" -eq 0 ]
    [[ $output == *"attempt 1/3"* ]]
    [ "$(cat "${BATS_TEST_TMPDIR}/sleeps")" = "7" ]
    git_test_repo_git merge-base --is-ancestor refs/remotes/origin/main HEAD
}
