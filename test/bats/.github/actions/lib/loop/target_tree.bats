#!/usr/bin/env bats
# shellcheck disable=SC2016

# Tests for .github/actions/lib/loop/target_tree.sh
#
# Use cases:
# - target_tree_resolve prints the given ref (origin/<ref> before a stale local branch), origin/<branch> without a ref, and fails on an unresolvable ref
# - target_tree_resolve fetches a branch-name ref with the branch, so an earlier remote-tracking copy never wins
# - target_tree_remove removes the worktree and its registration
# - target_tree_resolve returns 1 when the fetch fails and 2 when no commit resolves
# - target_tree_checkout creates a detached worktree and never switches the trusted checkout
# - target_tree_checkout resets a reused worktree and removes files left by an earlier target
# - target_tree_checkout fails without a path or a commit
# - target_tree_checkout_branch creates the worktree on a new branch at the commit, replacing what was at the path, and fails on missing arguments or an existing branch

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/target_tree.sh"
    TT_BARE="${BATS_TEST_TMPDIR}/origin.git"
    TT_SEED="${BATS_TEST_TMPDIR}/seed"
    TT_WORK="${BATS_TEST_TMPDIR}/work"
    git init -q --bare -b main "${TT_BARE}"
    git clone -q "${TT_BARE}" "${TT_SEED}" 2> /dev/null
    git -C "${TT_SEED}" config user.email "t@example.com"
    git -C "${TT_SEED}" config user.name "t"
    git -C "${TT_SEED}" checkout -q -b main
    printf 'trusted\n' > "${TT_SEED}/file.txt"
    git -C "${TT_SEED}" add -A
    git -C "${TT_SEED}" commit -q -m trusted
    git -C "${TT_SEED}" push -q origin main
    git -C "${TT_SEED}" checkout -q -b feature
    printf 'pr head\n' > "${TT_SEED}/file.txt"
    git -C "${TT_SEED}" commit -q -am pr
    git -C "${TT_SEED}" push -q origin feature
    TT_FEATURE_SHA="$(git -C "${TT_SEED}" rev-parse HEAD)"
    TT_MAIN_SHA="$(git -C "${TT_SEED}" rev-parse main)"
    git clone -q "${TT_BARE}" "${TT_WORK}" 2> /dev/null
}

@test "target_tree_resolve prints the given ref, origin/<branch> without one, and fails on an unresolvable ref" {
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_resolve feature '${TT_MAIN_SHA}' && target_tree_resolve feature"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "${TT_MAIN_SHA}" ]
    [ "${lines[1]}" = "${TT_FEATURE_SHA}" ]
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_resolve feature 0000000000000000000000000000000000000000"
    [ "$status" -eq 2 ]
    [ -z "$output" ]
}

@test "target_tree_resolve prefers origin/<ref> over a stale local branch of the same name" {
    git -C "${TT_WORK}" branch -q -f feature "${TT_MAIN_SHA}"
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_resolve feature feature"
    [ "$status" -eq 0 ]
    [ "${output}" = "${TT_FEATURE_SHA}" ]
}

@test "target_tree_resolve fetches a branch-name ref with the branch, so an earlier remote-tracking copy never wins" {
    local new_sha
    git -C "${TT_WORK}" fetch -q origin feature
    git -C "${TT_SEED}" checkout -q feature
    printf 'newer\n' > "${TT_SEED}/file.txt"
    git -C "${TT_SEED}" commit -q -am newer
    git -C "${TT_SEED}" push -q origin feature
    new_sha="$(git -C "${TT_SEED}" rev-parse HEAD)"
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_resolve main feature"
    [ "$status" -eq 0 ]
    [ "${output}" = "${new_sha}" ]
}

@test "target_tree_remove removes the worktree and its registration" {
    local tree="${BATS_TEST_TMPDIR}/tree"
    git -C "${TT_WORK}" fetch -q origin feature
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_checkout '${tree}' '${TT_FEATURE_SHA}' && target_tree_remove '${tree}' && target_tree_remove ''"
    [ "$status" -eq 0 ]
    [ ! -e "${tree}" ]
    [ "$(git -C "${TT_WORK}" worktree list | wc -l)" -eq 1 ]
}

@test "target_tree_resolve returns 1 when the fetch fails and 2 when no commit resolves" {
    local bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${bin}"
    printf '#!/bin/bash\ncase "$1" in fetch) exit 1 ;; *) exec %s "$@" ;; esac\n' "$(command -v git)" > "${bin}/git"
    chmod +x "${bin}/git"
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && sleep() { :; } && PATH='${bin}':\"\${PATH}\" target_tree_resolve feature"
    [ "$status" -eq 1 ]

    printf '#!/bin/bash\ncase "$1" in fetch) exit 0 ;; rev-parse) exit 1 ;; *) exec %s "$@" ;; esac\n' "$(command -v git)" > "${bin}/git"
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && PATH='${bin}':\"\${PATH}\" target_tree_resolve feature"
    [ "$status" -eq 2 ]
}

@test "target_tree_checkout creates a detached worktree and never switches the trusted checkout" {
    local tree="${BATS_TEST_TMPDIR}/tree" trusted_head
    trusted_head="$(git -C "${TT_WORK}" rev-parse HEAD)"
    git -C "${TT_WORK}" fetch -q origin feature
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_checkout '${tree}' '${TT_FEATURE_SHA}'"
    [ "$status" -eq 0 ]
    [ "$(cat "${tree}/file.txt")" = "pr head" ]
    [ "$(git -C "${tree}" rev-parse HEAD)" = "${TT_FEATURE_SHA}" ]
    [ "$(cat "${TT_WORK}/file.txt")" = "trusted" ]
    [ "$(git -C "${TT_WORK}" rev-parse HEAD)" = "${trusted_head}" ]
}

@test "target_tree_checkout resets a reused worktree and removes files left by an earlier target" {
    local tree="${BATS_TEST_TMPDIR}/tree"
    git -C "${TT_WORK}" fetch -q origin feature
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_checkout '${tree}' '${TT_FEATURE_SHA}' && touch '${tree}/stray' && printf 'edited\n' > '${tree}/file.txt' && target_tree_checkout '${tree}' '${TT_MAIN_SHA}'"
    [ "$status" -eq 0 ]
    [ "$(cat "${tree}/file.txt")" = "trusted" ]
    [ ! -e "${tree}/stray" ]
}

@test "target_tree_checkout_branch creates the worktree on a new branch at the commit" {
    local tree="${BATS_TEST_TMPDIR}/agent"
    mkdir -p "${tree}"
    touch "${tree}/leftover"
    git -C "${TT_WORK}" fetch -q origin feature
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_checkout_branch '${tree}' loop/x/1 '${TT_FEATURE_SHA}'"
    [ "$status" -eq 0 ]
    [ "$(git -C "${tree}" rev-parse --abbrev-ref HEAD)" = "loop/x/1" ]
    [ "$(git -C "${tree}" rev-parse HEAD)" = "${TT_FEATURE_SHA}" ]
    [ ! -e "${tree}/leftover" ]
    [ "$(git -C "${TT_WORK}" rev-parse --abbrev-ref HEAD)" = "main" ]
}

@test "target_tree_checkout_branch fails on missing arguments or an existing branch" {
    local tree="${BATS_TEST_TMPDIR}/agent2"
    run target_tree_checkout_branch "" loop/x/1 "${TT_MAIN_SHA}"
    [ "$status" -eq 1 ]
    run target_tree_checkout_branch "${tree}" "" "${TT_MAIN_SHA}"
    [ "$status" -eq 1 ]
    run target_tree_checkout_branch "${tree}" loop/x/1 ""
    [ "$status" -eq 1 ]
    run bash -c "cd '${TT_WORK}' && source '$(bats_workspace_root)/.github/actions/lib/loop/target_tree.sh' && target_tree_checkout_branch '${tree}' main '${TT_MAIN_SHA}'"
    [ "$status" -eq 1 ]
}

@test "target_tree_checkout fails without a path or a commit" {
    run target_tree_checkout "" "${TT_MAIN_SHA}"
    [ "$status" -eq 1 ]
    run target_tree_checkout "${BATS_TEST_TMPDIR}/tree" ""
    [ "$status" -eq 1 ]
}
