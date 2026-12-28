#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2154

# Tests for scripts/self/loop/close_idle_prs.sh
#
# Use cases:
# - closes only open Bot PRs of this repository that are idle for more than IDLE_DAYS, with a comment and without deleting the branch
# - a PR by a person, from a fork, with the no-loop label, or idle for exactly IDLE_DAYS stays open
# - an unreadable list or date closes nothing and fails
# - one failed close does not stop the others and makes the script fail
# - an invalid IDLE_DAYS or a missing repository is refused before any call

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    SCRIPT="$(bats_workspace_root)/scripts/self/loop/close_idle_prs.sh"
    export GH_LOG="${BATS_TEST_TMPDIR}/gh.log" PRS="${BATS_TEST_TMPDIR}/prs.json" FAIL_CLOSE=""
    export GITHUB_REPOSITORY=owner/repo GITHUB_RUN_ID=99
    # 2026-01-31T00:00:00Z
    export IDLE_NOW=1769817600
    unset IDLE_DAYS
    : > "${GH_LOG}"
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    cat > "${BATS_TEST_TMPDIR}/bin/gh" << 'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "${GH_LOG}"
case "$1 $2" in
    "pr list") [[ -f ${PRS} ]] || exit 1; cat "${PRS}" ;;
    "pr close") [[ $3 != "${FAIL_CLOSE}" ]] ;;
    *) exit 1 ;;
esac
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
    PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# pr prints one PR: number, updatedAt, optional jq overrides.
pr() {
    jq -nc --argjson n "$1" --arg at "$2" --argjson extra "${3:-null}" \
        '{number: $n, updatedAt: $at, author: {is_bot: true}, isCrossRepository: false, labels: [{name: "loop-automation"}]} + ($extra // {})'
}

# closed prints the numbers of the PRs that the script tried to close.
closed() {
    awk '$1 == "pr" && $2 == "close" { printf "%s ", $3 }' "${GH_LOG}"
}

@test "closes an idle loop PR with a comment and keeps its branch" {
    pr 1 2026-01-01T00:00:00Z | jq -s . > "${PRS}"
    run bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    [ "$(closed)" = "1 " ]
    grep -q -- '--label loop-automation' "${GH_LOG}"
    grep -q 'No activity for 14 days' "${GH_LOG}"
    grep -q 'owner/repo/actions/runs/99' "${GH_LOG}"
    [ "$(grep -c -- '--delete-branch' "${GH_LOG}")" -eq 0 ]
}

@test "continues after a failed close and exits 1" {
    {
        pr 1 2026-01-01T00:00:00Z
        pr 2 2026-01-01T00:00:00Z
    } | jq -s . > "${PRS}"
    FAIL_CLOSE=1 run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [ "$(closed)" = "1 2 " ]
}

@test "fails without closing anything when a date or the list cannot be read" {
    {
        pr 1 2026-01-01T00:00:00Z
        pr 2 unknown
    } | jq -s . > "${PRS}"
    run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [ -z "$(closed)" ]
    rm "${PRS}"
    run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [ -z "$(closed)" ]
}

@test "keeps PRs of a person, from a fork, with no-loop, and active ones" {
    {
        pr 1 2026-01-01T00:00:00Z '{"author":{"is_bot":false}}'
        pr 2 2026-01-01T00:00:00Z '{"isCrossRepository":true}'
        pr 3 2026-01-01T00:00:00Z '{"labels":[{"name":"loop-automation"},{"name":"no-loop"}]}'
        pr 4 2026-01-17T00:00:00Z
        pr 5 2026-01-16T23:59:59Z
    } | jq -s . > "${PRS}"
    run bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    [ "$(closed)" = "5 " ]
}

@test "refuses an invalid IDLE_DAYS or a missing repository before any call" {
    local days
    for days in 0 -1 x 1.5; do
        IDLE_DAYS="${days}" run bash "${SCRIPT}"
        [ "$status" -eq 1 ]
    done
    GITHUB_REPOSITORY="" run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [ ! -s "${GH_LOG}" ]
}

@test "reports when nothing is idle" {
    printf '[]' > "${PRS}"
    run bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    [[ $output == *"No loop PR has been idle"* ]]
}
