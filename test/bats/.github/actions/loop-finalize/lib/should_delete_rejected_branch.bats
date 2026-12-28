#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-finalize/lib/should_delete_rejected_branch.sh
#
# Use cases:
# - delivery none deletes the branch for any verdict
# - APPROVE with pr_create or pr_push keeps the branch
# - REJECT deletes the branch for pr_create and pr_push
# - an empty verdict keeps the branch for pr_create and pr_push
# - delivery issue_comment, issue_create and pr_review delete the branch for any verdict

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-finalize/lib/should_delete_rejected_branch.sh"
}

@test "deletes REJECT branches for pr_create and pr_push" {
    local d checked=0
    for d in pr_create pr_push; do
        run should_delete_rejected_branch REJECT "$d"
        [ "$status" -eq 0 ]
        checked=$((checked + 1))
    done
    [ "${checked}" -eq 2 ]
}

@test "deletes for issue_comment, issue_create and pr_review regardless of verdict" {
    local d v checked=0
    for d in issue_comment issue_create pr_review; do
        for v in APPROVE REJECT ""; do
            run should_delete_rejected_branch "$v" "$d"
            [ "$status" -eq 0 ]
            checked=$((checked + 1))
        done
    done
    [ "${checked}" -eq 9 ]
}

@test "deletes for delivery none regardless of verdict" {
    local v checked=0
    for v in APPROVE REJECT ""; do
        run should_delete_rejected_branch "$v" none
        [ "$status" -eq 0 ]
        checked=$((checked + 1))
    done
    [ "${checked}" -eq 3 ]
}

@test "keeps APPROVE and empty-verdict branches for pr_create and pr_push" {
    local d v checked=0
    for d in pr_create pr_push; do
        for v in APPROVE ""; do
            run should_delete_rejected_branch "$v" "$d"
            [ "$status" -eq 1 ]
            checked=$((checked + 1))
        done
    done
    [ "${checked}" -eq 4 ]
}
