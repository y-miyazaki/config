#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/github/.apm/skills/github-renovate-merge/scripts/merge.sh

# Use cases:
# - merges at the reviewed commit with the given method when every condition holds
# - --dry-run passes the checks without sending the merge
# - refuses, without merging, a PR that is not Renovate's, not at the reviewed commit,
#   a draft, not clean, behind its base, or whose checks failed, are unfinished, absent or unreadable
# - refuses, without merging, when a workflow run of the commit is unfinished, did not pass or is unreadable,
#   even though every check run passed; a commit without workflow runs is judged by its checks alone
# - refuses when the forge cannot be read, and rejects malformed arguments
# - RENOVATE_AUTHOR names another Renovate bot account, never a person

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

MERGE_SCRIPT=""
SHA="0123456789abcdef0123456789abcdef01234567"

# Mock gh: answers each REST read from a fixture file and logs every call.
install_merge_gh_mock() {
    local mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${MOCK_DIR}/gh.log"
case "$*" in
    *"--method PUT"*) cat "${MOCK_DIR}/merge.json" ;;
    *"/actions/runs?head_sha="*) cat "${MOCK_DIR}/workflow_runs.json" ;;
    *"/check-runs"*) cat "${MOCK_DIR}/runs.json" ;;
    *"/status"*) cat "${MOCK_DIR}/status.json" ;;
    *"/compare/"*) cat "${MOCK_DIR}/compare.json" ;;
    *"/pulls/"*) cat "${MOCK_DIR}/pull.json" ;;
    *)
        echo "unexpected gh invocation: $*" >&2
        exit 1
        ;;
esac
EOF
    chmod +x "${mock_bin}/gh"
    export PATH="${mock_bin}:${PATH}"
}

# write_pull: Write the pull request fixture, changed by a jq filter
write_pull() {
    jq -n --arg sha "${SHA}" '{
        state: "open", draft: false, user: {login: "renovate[bot]", type: "Bot"},
        head: {sha: $sha, repo: {full_name: "octocat/Hello-World"}},
        base: {ref: "main", repo: {full_name: "octocat/Hello-World"}},
        mergeable_state: "clean"
    } | '"${1:-.}" > "${MOCK_DIR}/pull.json"
}

setup() {
    BATS_WORKSPACE_ROOT="$(bats_workspace_root)"
    MERGE_SCRIPT="$(apm_skill_script_path github-renovate-merge merge.sh)"
    export MOCK_DIR="${BATS_TEST_TMPDIR}/mock"
    mkdir -p "${MOCK_DIR}"
    install_merge_gh_mock
    unset RENOVATE_AUTHOR
    write_pull
    echo '{"check_runs":[{"name":"test","status":"completed","conclusion":"success"},{"name":"docs","status":"completed","conclusion":"skipped"}]}' > "${MOCK_DIR}/runs.json"
    echo '{"workflow_runs":[{"name":"ci","status":"completed","conclusion":"success"},{"name":"docs","status":"completed","conclusion":"skipped"},{"name":"info","status":"completed","conclusion":"neutral"}]}' > "${MOCK_DIR}/workflow_runs.json"
    echo '{"statuses":[]}' > "${MOCK_DIR}/status.json"
    echo '{"behind_by":0}' > "${MOCK_DIR}/compare.json"
    echo '{"merged":true,"sha":"feedfacefeedfacefeedfacefeedfacefeedface"}' > "${MOCK_DIR}/merge.json"
}

# assert_refused: The last run failed with the reason and sent no merge
assert_refused() {
    [ "$status" -eq 1 ]
    [[ ${output} == *"refused: "*"$1"* ]]
    run grep -F -- "--method PUT" "${MOCK_DIR}/gh.log"
    [ "$status" -ne 0 ]
}

@test "dry run passes the checks without merging" {
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash --dry-run
    [ "$status" -eq 0 ]
    run jq -e --arg sha "${SHA}" '.merged == false and .dry_run == true and .number == 81 and .sha == $sha' <<< "${output}"
    [ "$status" -eq 0 ]
    run grep -F -- "--method PUT" "${MOCK_DIR}/gh.log"
    [ "$status" -ne 0 ]
}

@test "merges a pull request of the account in RENOVATE_AUTHOR" {
    write_pull '.user.login = "deps-bot"'
    RENOVATE_AUTHOR="deps-bot" run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    [ "$status" -eq 0 ]
    run grep -F -- "--method PUT" "${MOCK_DIR}/gh.log"
    [ "$status" -eq 0 ]
}

@test "merges at the reviewed commit with the given method" {
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash --repo octocat/Hello-World
    [ "$status" -eq 0 ]
    run jq -e '.merged == true and .number == 81 and .sha == "feedfacefeedfacefeedfacefeedfacefeedface"' <<< "${output}"
    [ "$status" -eq 0 ]
    run grep -F -- "--method PUT repos/octocat/Hello-World/pulls/81/merge -f sha=${SHA} -f merge_method=squash" "${MOCK_DIR}/gh.log"
    [ "$status" -eq 0 ]
}

@test "passes a commit without workflow runs when its checks succeeded" {
    echo '{"workflow_runs":[]}' > "${MOCK_DIR}/workflow_runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash --dry-run
    [ "$status" -eq 0 ]
    run grep -F -- "/actions/runs?head_sha=${SHA}" "${MOCK_DIR}/gh.log"
    [ "$status" -eq 0 ]
}

@test "refuses a Renovate account that is not a bot" {
    write_pull '.user = {login: "mallory", type: "User"}'
    RENOVATE_AUTHOR="mallory" run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "not a bot account"
}

@test "refuses a check that failed" {
    echo '{"check_runs":[{"name":"test","status":"completed","conclusion":"success"},{"name":"lint","status":"completed","conclusion":"failure"}]}' > "${MOCK_DIR}/runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "lint is failure"
}

@test "refuses a check that has not finished" {
    echo '{"check_runs":[{"name":"test","status":"in_progress","conclusion":null}]}' > "${MOCK_DIR}/runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "test is in_progress"
}

@test "refuses a commit status that is pending" {
    echo '{"statuses":[{"context":"ci/ext","state":"pending"}]}' > "${MOCK_DIR}/status.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "ci/ext is pending"
}

@test "refuses a draft" {
    write_pull '.draft = true'
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "draft"
}

@test "refuses a head behind its base" {
    echo '{"behind_by":1}' > "${MOCK_DIR}/compare.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "1 commit(s) behind main"
}

@test "refuses a head branch in another repository" {
    write_pull '.head.repo.full_name = "mallory/Hello-World"'
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "another repository"
}

@test "refuses a head that is not the reviewed commit" {
    write_pull '.head.sha = "ffffffffffffffffffffffffffffffffffffffff"'
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "not the reviewed commit"
}

@test "refuses a merge state that is not clean" {
    write_pull '.mergeable_state = "blocked"'
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "merge state is blocked"
}

@test "refuses a pull request that is closed" {
    write_pull '.state = "closed"'
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "PR is closed"
}

@test "refuses a pull request that is not by Renovate" {
    write_pull '.user.login = "mallory"'
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "author mallory is not renovate[bot]"
}

@test "refuses a short commit sha" {
    run bash "${MERGE_SCRIPT}" 81 0123456 squash
    [ "$status" -eq 1 ]
    [[ ${output} == *"HEAD_SHA is not a full commit SHA"* ]]
    [ ! -e "${MOCK_DIR}/gh.log" ]
}

@test "refuses a workflow run on a later page that has not finished" {
    echo '{"workflow_runs":[{"name":"late","status":"queued","conclusion":null}]}' >> "${MOCK_DIR}/workflow_runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "workflow late is queued"
}

@test "refuses a workflow run that failed without a check run" {
    echo '{"workflow_runs":[{"name":"ci","status":"completed","conclusion":"success"},{"name":"broken","status":"completed","conclusion":"startup_failure"}]}' > "${MOCK_DIR}/workflow_runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "workflow broken is startup_failure"
}

@test "refuses an unknown merge method" {
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" fast-forward
    [ "$status" -eq 1 ]
    [[ ${output} == *"MERGE_METHOD is not squash, merge or rebase"* ]]
}

@test "refuses when check runs cannot be parsed though a status succeeded" {
    echo '{"statuses":[{"context":"ci/ext","state":"success"}]}' > "${MOCK_DIR}/status.json"
    echo '{"message":"oops"}' > "${MOCK_DIR}/runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "cannot parse the check runs"
    : > "${MOCK_DIR}/runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "cannot parse the check runs"
}

@test "refuses when mergeability is unknown" {
    write_pull '.mergeable_state = "unknown"'
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "still unknown"
}

@test "refuses when no check exists" {
    echo '{"workflow_runs":[]}' > "${MOCK_DIR}/workflow_runs.json"
    echo '{"check_runs":[]}' > "${MOCK_DIR}/runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "no check has succeeded"
}

@test "refuses when only a workflow run succeeded" {
    echo '{"check_runs":[]}' > "${MOCK_DIR}/runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "no check has succeeded"
}

@test "refuses when the pull request cannot be read" {
    rm "${MOCK_DIR}/pull.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "cannot read PR #81"
}

@test "refuses when workflow runs cannot be parsed" {
    echo '{"message":"oops"}' > "${MOCK_DIR}/workflow_runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "cannot parse the workflow runs"
    : > "${MOCK_DIR}/workflow_runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "cannot parse the workflow runs"
}

@test "refuses when workflow runs cannot be read" {
    rm "${MOCK_DIR}/workflow_runs.json"
    run bash "${MERGE_SCRIPT}" 81 "${SHA}" squash
    assert_refused "cannot read the workflow runs"
}
