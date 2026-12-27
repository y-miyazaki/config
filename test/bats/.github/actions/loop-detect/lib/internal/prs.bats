#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-detect/lib/internal/prs.sh

# Use cases:
# - prs_list_open returns empty when detect_pr_enabled is false
# - prs_out_of_scope allows bot author listed in detect_pr_bot_allowlist
# - prs_out_of_scope allows bot author when scoped intake selected the PR explicitly
# - prs_out_of_scope excludes bot authors when detect_pr_bot_allowlist is empty
# - prs_out_of_scope uses the one bot definition: app/<slug> and [bot] logins count as bots, a human login does not
# - prs_out_of_scope excludes bot authors when scoped intake is false
# - prs_list_open admits bot-authored PRs under DETECT_PR_NUMBER
# - prs_list_open keeps draft/label exclusions for scoped bot PRs
# - prs_list_open drops a named fork PR with a notice naming the reason, and requests only the PR fields the scope rule reads
# - prs_list_open still drops bot-authored PRs when scanning without a scoped number
# - prs_out_of_scope excludes draft when draft token is set
# - prs_out_of_scope puts a fork or unknown head out of scope whatever the tokens (the obsolete fork token changes nothing)
# - prs_out_of_scope excludes label match
# - prs_out_of_scope excludes wip_title when token is set
# - prs_list_open warns when gh pr list fails instead of failing silently
# - prs_out_of_scope wip_title matches wip as a word in any case and not words that start with wip
# - prs_list_open fails when gh missing and detect_pr_enabled is true
# - prs_list_open with DETECT_PR_NUMBER warns when that PR cannot be read

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-detect/lib/internal/_init.sh"
    DETECT_PR_ENABLED="false"
    OPEN_PRS_JSON=()
}

pr_json_with_labels() {
    local labels_json="$1"
    jq -nc --argjson labels "${labels_json}" \
        '{number:1,title:"fix",isDraft:false,author:{login:"alice"},labels:$labels,isCrossRepository:false}'
}

@test "prs_list_open returns empty when detect_pr_enabled is false" {
    DETECT_PR_ENABLED="false"
    run prs_list_open "fork,draft" "" "token"
    [ "$status" -eq 0 ]
    [ "${#OPEN_PRS_JSON[@]}" -eq 0 ]
}

@test "prs_out_of_scope allows bot author when scoped intake is true" {
    local pr
    pr='{"number":1,"title":"loop fix","isDraft":false,"author":{"login":"app/repo-maintenance-bot"},"labels":[],"isCrossRepository":false}'
    run prs_out_of_scope "${pr}" "fork" "" "true"
    [ "$status" -eq 1 ]
}

@test "prs_out_of_scope allows bot author listed in detect_pr_bot_allowlist" {
    local pr
    pr='{"number":1,"title":"deps","isDraft":false,"author":{"login":"dependabot","is_bot":true},"labels":[],"isCrossRepository":false}'
    run prs_out_of_scope "${pr}" "fork" "dependabot"
    [ "$status" -eq 1 ]
}

@test "prs_out_of_scope uses the one bot definition for app slug and bot suffix logins" {
    local login pr
    for login in "app/renovate" "renovate[bot]" "app/repo-maintenance-bot"; do
        pr="{\"number\":1,\"title\":\"t\",\"isDraft\":false,\"author\":{\"login\":\"${login}\"},\"labels\":[],\"isCrossRepository\":false}"
        run prs_out_of_scope "${pr}" "" "" "false"
        [ "$status" -eq 0 ]
    done
    pr='{"number":1,"title":"t","isDraft":false,"author":{"login":"alice"},"labels":[],"isCrossRepository":false}'
    run prs_out_of_scope "${pr}" "" "" "false"
    [ "$status" -eq 1 ]
}

@test "prs_out_of_scope excludes bot authors when detect_pr_bot_allowlist is empty" {
    local pr
    pr='{"number":1,"title":"deps","isDraft":false,"author":{"login":"dependabot","is_bot":true},"labels":[],"isCrossRepository":false}'
    run prs_out_of_scope "${pr}" "fork" ""
    [ "$status" -eq 0 ]
}

@test "prs_out_of_scope excludes bot authors when scoped intake is false" {
    local pr
    pr='{"number":1,"title":"deps","isDraft":false,"author":{"login":"dependabot","is_bot":true},"labels":[],"isCrossRepository":false}'
    run prs_out_of_scope "${pr}" "fork" "" "false"
    [ "$status" -eq 0 ]
}

@test "prs_out_of_scope excludes draft when draft token is set" {
    local pr
    pr='{"number":1,"title":"wip","isDraft":true,"author":{"login":"alice"},"labels":[],"isCrossRepository":false}'
    run prs_out_of_scope "${pr}" "draft" ""
    [ "$status" -eq 0 ]
}

@test "prs_out_of_scope puts a fork or unknown head out of scope whatever the tokens" {
    local pr
    pr='{"number":1,"title":"fix","isDraft":false,"isCrossRepository":true,"author":{"login":"alice"},"labels":[]}'
    run prs_out_of_scope "${pr}" "fork" ""
    [ "$status" -eq 0 ]
    run prs_out_of_scope "${pr}" "" "" "true"
    [ "$status" -eq 0 ]
    run prs_out_of_scope '{"number":1,"title":"fix","author":{"login":"alice"},"labels":[]}' "" ""
    [ "$status" -eq 0 ]
    run prs_out_of_scope '{"number":1,"title":"fix","isCrossRepository":false,"author":{"login":"alice"},"labels":[]}' "fork" ""
    [ "$status" -eq 1 ]
}

@test "prs_out_of_scope excludes label match" {
    local pr
    pr="$(pr_json_with_labels '[{"name":"no-loop"}]')"
    run prs_out_of_scope "${pr}" "label:no-loop" ""
    [ "$status" -eq 0 ]
}

@test "prs_out_of_scope excludes wip_title when token is set" {
    local pr
    pr='{"number":1,"title":"WIP: auth refactor","isDraft":false,"author":{"login":"alice"},"labels":[],"isCrossRepository":false}'
    run prs_out_of_scope "${pr}" "wip_title" ""
    [ "$status" -eq 0 ]
}

@test "prs_out_of_scope wip_title matches wip as a word in any case and not words that start with wip" {
    local title pr
    for title in "[wip] fix" "[WIP] fix" "Wip: fix" "wip fix" "WIP"; do
        pr="{\"number\":1,\"title\":\"${title}\",\"isDraft\":false,\"author\":{\"login\":\"alice\"},\"labels\":[],\"isCrossRepository\":false}"
        run prs_out_of_scope "${pr}" "wip_title" ""
        [ "$status" -eq 0 ]
    done
    for title in "Wipe stale cache entries" "wiping tmp dir" "Add wipe command"; do
        pr="{\"number\":1,\"title\":\"${title}\",\"isDraft\":false,\"author\":{\"login\":\"alice\"},\"labels\":[],\"isCrossRepository\":false}"
        run prs_out_of_scope "${pr}" "wip_title" ""
        [ "$status" -eq 1 ]
    done
}

@test "prs_list_open warns when gh pr list fails instead of failing silently" {
    local mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    printf '#!/bin/bash\nexit 1\n' > "${mock_bin}/gh"
    chmod +x "${mock_bin}/gh"
    run env PATH="${mock_bin}:${PATH}" DETECT_PR_ENABLED=true bash -c '
        set -euo pipefail
        source "'"$(bats_workspace_root)"'/.github/actions/loop-detect/lib/internal/_init.sh"
        prs_list_open "" "" "tok"
    '
    [[ $output == *"gh pr list failed"* ]]
}

@test "prs_list_open warns when the open PR list reaches the cap" {
    local mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    printf '#!/bin/bash\njq -nc "[range(200) | {number: ., isCrossRepository: true}]"\n' > "${mock_bin}/gh"
    chmod +x "${mock_bin}/gh"
    run env PATH="${mock_bin}:${PATH}" DETECT_PR_ENABLED=true bash -c '
        set -euo pipefail
        source "'"$(bats_workspace_root)"'/.github/actions/loop-detect/lib/internal/_init.sh"
        prs_list_open "" "" "tok"
    '
    [[ $output == *"200 open pull requests listed"* ]]
}

@test "prs_list_open does not warn below the cap" {
    local mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    printf '#!/bin/bash\necho "[]"\n' > "${mock_bin}/gh"
    chmod +x "${mock_bin}/gh"
    run env PATH="${mock_bin}:${PATH}" DETECT_PR_ENABLED=true bash -c '
        set -euo pipefail
        source "'"$(bats_workspace_root)"'/.github/actions/loop-detect/lib/internal/_init.sh"
        prs_list_open "" "" "tok"
    '
    [[ $output != *"open pull requests listed"* ]]
}

@test "prs_list_open fails when gh missing and detect_pr_enabled is true" {
    local repo_root empty_bin

    repo_root="$(bats_workspace_root)"
    empty_bin="${BATS_TEST_TMPDIR}/empty-bin"
    mkdir -p "${empty_bin}"
    run bash -c '
        set -euo pipefail
        # shellcheck disable=SC1091
        source "'"${repo_root}"'/.github/actions/loop-detect/lib/internal/_init.sh"
        DETECT_PR_ENABLED="true"
        PATH="'"${empty_bin}"'"
        command -v gh > /dev/null 2>&1 && exit 99
        prs_list_open "fork" "" "token"
    '
    [ "$status" -eq 1 ]
    [[ $output == *"gh CLI is required"* ]]
}

@test "prs_list_open with DETECT_PR_NUMBER fetches that PR via gh pr view" {
    local mock_bin
    mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "pr" && "$2" == "view" && "$3" == "42" ]]; then
    printf '%s\n' '{"number":42,"title":"fix","headRefName":"feature/x","headRefOid":"abc","baseRefName":"main","isDraft":false,"author":{"login":"alice"},"labels":[],"maintainerCanModify":true,"isCrossRepository":false,"state":"OPEN"}'
    exit 0
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF
    chmod +x "${mock_bin}/gh"
    DETECT_PR_ENABLED="true"
    DETECT_PR_NUMBER="42"
    PATH="${mock_bin}:${PATH}"
    prs_list_open "fork,label:no-loop" "" "token"
    [ "${#OPEN_PRS_JSON[@]}" -eq 1 ]
    run jq -e '.number == 42 and .headRefName == "feature/x"' <<< "${OPEN_PRS_JSON[0]}"
    [ "$status" -eq 0 ]
}

@test "prs_list_open with DETECT_PR_NUMBER fetches when detect_pr_enabled is false" {
    local mock_bin
    mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "pr" && "$2" == "view" && "$3" == "7" ]]; then
    printf '%s\n' '{"number":7,"title":"draft ok","headRefName":"feat","headRefOid":"def","baseRefName":"main","isDraft":true,"author":{"login":"alice"},"labels":[],"maintainerCanModify":true,"isCrossRepository":false,"state":"OPEN"}'
    exit 0
fi
exit 1
EOF
    chmod +x "${mock_bin}/gh"
    DETECT_PR_ENABLED="false"
    DETECT_PR_NUMBER="7"
    PATH="${mock_bin}:${PATH}"
    prs_list_open "fork,label:no-loop" "" "token"
    [ "${#OPEN_PRS_JSON[@]}" -eq 1 ]
}

@test "prs_list_open with DETECT_PR_NUMBER admits bot-authored PRs" {
    local mock_bin
    mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/bin/bash
printf '%s\n' '{"number":936,"title":"loop autofix","headRefName":"loop/github-issue-autofix/x","headRefOid":"abc","baseRefName":"main","isDraft":false,"author":{"login":"app/repo-maintenance-bot"},"labels":[{"name":"loop-automation"}],"maintainerCanModify":true,"isCrossRepository":false,"state":"OPEN"}'
exit 0
EOF
    chmod +x "${mock_bin}/gh"
    DETECT_PR_ENABLED="true"
    DETECT_PR_NUMBER="936"
    PATH="${mock_bin}:${PATH}"
    prs_list_open "fork,label:no-loop" "" "token"
    [ "${#OPEN_PRS_JSON[@]}" -eq 1 ]
}

@test "prs_list_open with DETECT_PR_NUMBER keeps label exclusions for bot PRs" {
    local mock_bin
    mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/bin/bash
printf '%s\n' '{"number":937,"title":"loop autofix","headRefName":"loop/x","headRefOid":"abc","baseRefName":"main","isDraft":false,"author":{"login":"app/repo-maintenance-bot"},"labels":[{"name":"no-loop"}],"maintainerCanModify":true,"isCrossRepository":false,"state":"OPEN"}'
exit 0
EOF
    chmod +x "${mock_bin}/gh"
    DETECT_PR_ENABLED="true"
    DETECT_PR_NUMBER="937"
    PATH="${mock_bin}:${PATH}"
    prs_list_open "fork,label:no-loop" "" "token"
    [ "${#OPEN_PRS_JSON[@]}" -eq 0 ]
}

@test "prs_list_open with DETECT_PR_NUMBER drops a fork PR with a notice and requests only the fields it reads" {
    local mock_bin args="${BATS_TEST_TMPDIR}/gh_args"
    mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << EOF
#!/bin/bash
printf '%s\n' "\$*" >> '${args}'
printf '%s\n' '{"number":939,"title":"fix","headRefName":"f","headRefOid":"abc","baseRefName":"main","isDraft":false,"author":{"login":"alice"},"labels":[],"isCrossRepository":true,"state":"OPEN"}'
exit 0
EOF
    chmod +x "${mock_bin}/gh"
    DETECT_PR_ENABLED="false"
    DETECT_PR_NUMBER="939"
    PATH="${mock_bin}:${PATH}"
    run prs_list_open "" "" "token"
    [ "$status" -eq 0 ]
    [[ $output == *"::notice::pull_request:939 is out of scope: head_untrusted"* ]]
    prs_list_open "" "" "token" > /dev/null
    [ "${#OPEN_PRS_JSON[@]}" -eq 0 ]
    run grep -c -e headRepository -e maintainerCanModify "${args}"
    [ "$output" = "0" ]
}

@test "prs_list_open without DETECT_PR_NUMBER still drops bot-authored PRs" {
    local mock_bin
    mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/bin/bash
printf '%s\n' '[{"number":938,"title":"deps","headRefName":"renovate/x","headRefOid":"abc","baseRefName":"main","isDraft":false,"author":{"login":"renovate-bot"},"labels":[],"maintainerCanModify":true,"isCrossRepository":false}]'
exit 0
EOF
    chmod +x "${mock_bin}/gh"
    DETECT_PR_ENABLED="true"
    DETECT_PR_NUMBER=""
    PATH="${mock_bin}:${PATH}"
    prs_list_open "fork" "" "token"
    [ "${#OPEN_PRS_JSON[@]}" -eq 0 ]
}

@test "prs_list_open with DETECT_PR_NUMBER omits closed PRs" {
    local mock_bin
    mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/bin/bash
printf '%s\n' '{"number":9,"title":"done","headRefName":"feat","headRefOid":"ghi","baseRefName":"main","isDraft":false,"author":{"login":"alice"},"labels":[],"isCrossRepository":false,"state":"MERGED"}'
exit 0
EOF
    chmod +x "${mock_bin}/gh"
    DETECT_PR_ENABLED="true"
    DETECT_PR_NUMBER="9"
    PATH="${mock_bin}:${PATH}"
    prs_list_open "fork" "" "token"
    [ "${#OPEN_PRS_JSON[@]}" -eq 0 ]
}

@test "prs_list_open with DETECT_PR_NUMBER warns when that PR cannot be read" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    printf '#!/bin/bash\nexit 1\n' > "${BATS_TEST_TMPDIR}/bin/gh"
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
    PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
    DETECT_PR_ENABLED="true"
    DETECT_PR_NUMBER="42"

    run prs_list_open "" "" "token"
    [ "$status" -eq 0 ]
    [[ $output == *"::warning::pull_request:42 could not be read"* ]]
}
