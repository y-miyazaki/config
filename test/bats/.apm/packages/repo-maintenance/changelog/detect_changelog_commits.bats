#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/repo-maintenance/.apm/skills/changelog/scripts/detect_changelog_commits.sh

# Use cases:
# - parse_commit_subject accepts conventional feat commit
# - parse_commit_subject accepts renovate prefix
# - parse_commit_subject accepts chore deps scope
# - parse_commit_subject rejects plain message
# - parse_commit_subject marks breaking header
# - is_loop_maintenance_commit skips chore changelog scope
# - is_loop_maintenance_commit skips subject with loop-changelog marker
# - is_loop_maintenance_commit ignores a squash-merge (#N) suffix when matching maintenance subjects
# - is_loop_maintenance_commit allows regular feat commits
# - is_loop_maintenance_commit skips promote and clear_pending state commits and only those
# - detect_changelog_commits range scope returns feat commit
# - detect_changelog_commits range scope returns error JSON when --since is not a commit
# - detect_changelog_commits skips loop maintenance commit in range
# - detect_changelog_commits marks breaking only on a BREAKING CHANGE footer, not on prose
# - detect_changelog_commits reports changelog_exists false when missing
# - detect_changelog_commits reports changelog_exists true when present
# - … and 7 more scenarios covered by @test names

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DETECT_SCRIPT="$(apm_skill_script_path changelog detect_changelog_commits.sh)"

setup() {
    bats_source_apm_skill changelog detect_changelog_commits.sh
}

@test "parse_commit_subject accepts conventional feat commit" {
    local commit_type="" scope="" breaking="" rest=""
    parse_commit_subject "feat(api): add endpoint" commit_type scope breaking rest
    [ "${commit_type}" = "feat" ]
    [ "${scope}" = "api" ]
    [ "${rest}" = "add endpoint" ]
    [ "${breaking}" = "false" ]
}

@test "parse_commit_subject accepts renovate prefix" {
    local commit_type="" scope="" breaking="" rest=""
    parse_commit_subject "renovate(mise): update pnpm" commit_type scope breaking rest
    [ "${commit_type}" = "renovate" ]
    [ "${scope}" = "mise" ]
}

@test "parse_commit_subject accepts chore deps scope" {
    local commit_type="" scope="" breaking="" rest=""
    parse_commit_subject "chore(deps): bump lodash" commit_type scope breaking rest
    [ "${commit_type}" = "chore" ]
    [ "${scope}" = "deps" ]
}

@test "parse_commit_subject rejects plain message" {
    local commit_type="" scope="" breaking="" rest=""
    run parse_commit_subject "update something" commit_type scope breaking rest
    [ "$status" -eq 1 ]
}

@test "parse_commit_subject marks breaking header" {
    local commit_type="" scope="" breaking="" rest=""
    parse_commit_subject "feat!: drop legacy api" commit_type scope breaking rest
    [ "${commit_type}" = "feat" ]
    [ "${breaking}" = "true" ]
}

@test "is_loop_maintenance_commit skips chore changelog scope" {
    run is_loop_maintenance_commit "chore" "changelog" "update CHANGELOG.md (changelog)"
    [ "$status" -eq 0 ]
}

@test "is_loop_maintenance_commit skips subject with loop-changelog marker" {
    run is_loop_maintenance_commit "fix" "docs" "tweak wording (loop-changelog)"
    [ "$status" -eq 0 ]
}

@test "is_loop_maintenance_commit skips loop run log commits" {
    run is_loop_maintenance_commit "chore" "loop" "append run log [skip ci]"
    [ "$status" -eq 0 ]
}

@test "is_loop_maintenance_commit skips loop state commits" {
    run is_loop_maintenance_commit "chore" "loop" "update state [skip ci]"
    [ "$status" -eq 0 ]
}

@test "is_loop_maintenance_commit allows human chore loop commits" {
    run is_loop_maintenance_commit "chore" "loop" "increase agent_maker_max_turns to 15"
    [ "$status" -eq 1 ]
}

@test "is_loop_maintenance_commit skips promote and clear_pending state commits and only those" {
    run is_loop_maintenance_commit "chore" "loop" "promote state for PR #12 [skip ci]"
    [ "$status" -eq 0 ]
    run is_loop_maintenance_commit "chore" "loop" "clear_pending state for PR #12 [skip ci]"
    [ "$status" -eq 0 ]
    run is_loop_maintenance_commit "chore" "loop" "promote state [skip ci]"
    [ "$status" -eq 1 ]
    run is_loop_maintenance_commit "feat" "loop" "promote state for PR #1"
    [ "$status" -eq 1 ]
    run is_loop_maintenance_commit "chore" "other" "promote state for PR #1"
    [ "$status" -eq 1 ]
}

@test "is_loop_maintenance_commit ignores a squash-merge (#N) suffix" {
    run is_loop_maintenance_commit "chore" "loop" "update state [skip ci] (#1240)"
    [ "$status" -eq 0 ]
    run is_loop_maintenance_commit "chore" "loop" "append run log [skip ci] (#7)"
    [ "$status" -eq 0 ]
    run is_loop_maintenance_commit "chore" "loop" "promote state for PR #12 [skip ci] (#13)"
    [ "$status" -eq 0 ]
    run is_loop_maintenance_commit "chore" "loop" "increase agent_maker_max_turns to 15 (#9)"
    [ "$status" -eq 1 ]
}

@test "is_loop_maintenance_commit allows regular feat commits" {
    run is_loop_maintenance_commit "feat" "api" "add endpoint"
    [ "$status" -eq 1 ]
}

@test "detect_changelog_commits range scope returns error JSON when --since is not a commit" {
    git_test_repo_setup
    git_test_repo_commit "feat(api): add endpoint"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since 1111111111111111111111111111111111111111"
    [ "$status" -eq 1 ]
    jq -e '.status == "error" and (.message | contains("--since is not a commit"))' <<< "${output}"
}

@test "detect_changelog_commits marks breaking only on a BREAKING CHANGE footer" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" commit -q --allow-empty -m "feat: prose" -m "This is not a breaking change: old calls work"
    git -C "${GIT_TEST_REPO}" commit -q --allow-empty -m "feat: footer" -m "BREAKING CHANGE: removed the old call"
    git -C "${GIT_TEST_REPO}" commit -q --allow-empty -m "feat: hyphen" -m "BREAKING-CHANGE: removed the old call"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    jq -e '(.commits | length) == 3
        and all(.commits[]; (.breaking | tostring) == (if (.subject | contains("prose")) then "false" else "true" end))' <<< "${output}"
}

@test "detect_changelog_commits range scope returns feat commit" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "feat(api): add endpoint"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    assert_detect_changelog_ok_json "${output}" "range" "${base}"
    run jq -e '.commits[0].type == "feat" and (.commits[0].subject | contains("add endpoint"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits skips loop maintenance commit in range" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "chore(changelog): update CHANGELOG.md (changelog)"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    assert_detect_changelog_ok_json "${output}" "range" "${base}"
    run jq -e '.skip == true and .commits == []' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits reports changelog_exists false when missing" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "fix: repair parser"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '.changelog_exists == false' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits reports changelog_exists true when present" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "fix: repair parser"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '.changelog_exists == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits all scope is bounded by CHANGELOG_MAX_COMMITS" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    local i
    for i in $(seq 1 5); do
        git_test_repo_commit "chore: seed ${i}"
    done
    git_test_repo_run "env CHANGELOG_MAX_COMMITS=2 bash '${DETECT_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_changelog_ok_json "${output}" "all"
    run jq -e '.commit_range == "HEAD~2..HEAD"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits includes repository_url from GitHub Actions env" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "feat(api): add endpoint"
    git_test_repo_run "env GITHUB_SERVER_URL='https://github.com' GITHUB_REPOSITORY='octocat/hello' bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    assert_detect_changelog_ok_json "${output}" "range" "${base}"
    run jq -e \
        '.repository == "octocat/hello"
         and .repository_url == "https://github.com/octocat/hello"
         and (.compare_url | startswith("https://github.com/octocat/hello/compare/"))' \
        <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits rejects staged scope" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope staged"
    [ "$status" -eq 1 ]
    assert_detect_changelog_error_json "${output}" "must be all or range"
}

@test "detect_changelog_commits emits error JSON when jq is missing" {
    local fakebin exe base dir

    fakebin="${BATS_TEST_TMPDIR}/fakebin"
    mkdir -p "${fakebin}"
    for dir in /usr/bin /bin; do
        for exe in "${dir}"/*; do
            base="$(basename "${exe}")"
            [[ ${base} == "jq" ]] && continue
            [[ -e "${fakebin}/${base}" ]] && continue
            ln -sf "${exe}" "${fakebin}/${base}"
        done
    done

    run env PATH="${fakebin}" bash "${DETECT_SCRIPT}" --scope all
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and (.message | contains("Missing required tools"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits honors CHANGELOG_FILE for changelog_file path" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    git_test_repo_run "env CHANGELOG_FILE='notes/CHANGES.md' bash '${DETECT_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    [[ $output == *'"changelog_file": "notes/CHANGES.md"'* ]] \
        || [[ $output == *'"changelog_file":"notes/CHANGES.md"'* ]]
}

@test "detect_changelog_commits detects undocumented release from pin subject" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.5] - 2026-07-11\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "chore: pin all to v1.8.16"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '(.releases | length) > 0 and (.releases[0].version == "1.8.16")' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits skips documented release version" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.16] - 2026-07-12\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "chore: pin all to v1.8.16"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    [[ $output != *'"version": "1.8.16"'* ]]
}

@test "detect_changelog_commits skips tags older than the oldest documented version" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.5] - 2026-07-11\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git -C "${GIT_TEST_REPO}" tag v1.0.0
    git -C "${GIT_TEST_REPO}" tag v1.8.5
    git_test_repo_commit "chore: bump"
    git -C "${GIT_TEST_REPO}" tag v1.8.6
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -r '[.releases[].version] | join(",")' <<< "${output}"
    [ "$output" = "1.8.6" ]
}

@test "detect_changelog_commits skips pin subjects older than the oldest documented version" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.5] - 2026-07-11\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git_test_repo_commit "chore: pin all to v1.0.0"
    git_test_repo_commit "chore: pin all to v1.8.6"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -r '[.releases[].version] | join(",")' <<< "${output}"
    [ "$output" = "1.8.6" ]
}

@test "detect_changelog_commits release commit_shas exclude commits of the previous release" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.5] - 2026-07-11\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git -C "${GIT_TEST_REPO}" tag v1.8.5
    git_test_repo_commit "feat: first"
    local first
    first="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" tag v1.8.6
    git_test_repo_commit "feat: second"
    local second
    second="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" tag v1.8.7
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e --arg a "${first}" --arg b "${second}" \
        '(.releases[] | select(.version == "1.8.7") | .commit_shas) == [$b]
         and ((.releases[] | select(.version == "1.8.6") | .commit_shas) | index($a) != null)' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits keeps commits tagged only with a pre-release tag" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.5] - 2026-07-11\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git -C "${GIT_TEST_REPO}" tag v1.8.5
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "feat: add alpha"
    local a
    a="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" tag v1.9.0-rc1
    git -C "${GIT_TEST_REPO}" tag v1.9.0rc1
    git_test_repo_commit "feat: add beta"
    git -C "${GIT_TEST_REPO}" tag v1.9.0
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e --arg a "${a}" '(.releases[] | select(.version == "1.9.0") | .commit_shas) | index($a) != null' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits ignores versions of other tools in pin-like subjects" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.5] - 2026-07-11\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "renovate(mise): Update dependency pinact to v5.0.2"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '.releases | length == 0' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits includes range commits in tag release commit_shas" {
    git_test_repo_setup
    printf '# Changelog\n\n## [Unreleased]\n\n## [1.8.5] - 2026-07-11\n' > "${GIT_TEST_REPO}/CHANGELOG.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add CHANGELOG.md file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base feat_sha
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git_test_repo_commit "feat(api): add endpoint"
    feat_sha="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" tag -a v1.8.16 -m "release 1.8.16"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e \
        --arg feat_sha "${feat_sha}" \
        '.releases[] | select(.version == "1.8.16") | .commit_shas | index($feat_sha) != null' \
        <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changelog_commits script validates ok response format on workspace repo" {
    local workspace since_ref json

    workspace="$(bats_workspace_root)"
    if ! since_ref="$(bats_resolve_since_ref "${workspace}")"; then
        skip "not enough git history for relative since ref"
    fi

    run bash -c "cd '${workspace}' && bash '${DETECT_SCRIPT}' --scope range --since '${since_ref}'"
    [ "$status" -eq 0 ]
    json="${output}"
    assert_detect_changelog_ok_json "${json}" "range" "${since_ref}"
    run jq -e --arg since_ref "${since_ref}" '.commit_range == ($since_ref + "..HEAD")' <<< "${json}"
    [ "$status" -eq 0 ]
    run jq -e '
        (.commits | map(select(.type == "feat" or .type == "fix" or .type == "docs"))) as $conventional
        | if ($conventional | length) == 0 then
            true
        else
            ($conventional | all(.breaking == false))
        end
    ' <<< "${json}"
    [ "$status" -eq 0 ]
}
