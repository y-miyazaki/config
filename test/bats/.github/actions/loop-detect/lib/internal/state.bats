#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

bats_require_minimum_version 1.5.0
# Tests for .github/actions/loop-detect/lib/internal/state.sh

# Use cases:
# - state_target_pending_pr_state reports none, OPEN, CLOSED, MERGED or unknown (a fact; admission decides what blocks)
# - state_target_apply_merged_pending promotes pending.sha only for a MERGED pending PR
# - state_target_detect_scope is range with a stored last_sha and all on a first run
# - state_target_last_sha returns the stored sha unchanged unless verification is requested
# - state_target_last_sha falls back to HEAD~10 with a stderr warning for an unreachable sha when verifying
# - state_target_last_sha resolves the fallback from the given head commit and never switches the checkout
# - state_target_open_rejections_prompt drops entries with an unexpected shape

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

install_gh_pr_state_mock() {
    local state="$1"
    local mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << EOF
#!/usr/bin/env bash
if [[ \$1 == "pr" && \$2 == "view" ]]; then
    printf '%s\\n' "${state}"
    exit 0
fi
exit 1
EOF
    chmod +x "${mock_bin}/gh"
    export PATH="${mock_bin}:${PATH}"
}

install_gh_failing_mock() {
    local mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << 'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod +x "${mock_bin}/gh"
    export PATH="${mock_bin}:${PATH}"
}

setup() {
    bats_source_rel ".github/actions/loop-detect/lib/internal/_init.sh"
}

@test "state_target_pending_pr_state reports none when pending is absent or its pr is not a number" {
    run state_target_pending_pr_state '{"last_sha":"abc123"}'
    [ "$status" -eq 0 ]
    [ "$output" = "none" ]
    run state_target_pending_pr_state '{"pending":{"pr":"42","sha":"abc123"}}'
    [ "$output" = "none" ]
}

@test "state_target_pending_pr_state reports the live state of the pending PR" {
    local state
    for state in OPEN CLOSED MERGED; do
        install_gh_pr_state_mock "${state}"
        export GITHUB_TOKEN='test-token'
        run state_target_pending_pr_state '{"pending":{"pr":42,"sha":"abc123"}}'
        [ "$status" -eq 0 ]
        [ "$output" = "${state}" ]
    done
}

@test "state_target_pending_pr_state reports unknown when gh cannot resolve the PR or the token is missing" {
    bats_require_minimum_version 1.5.0
    install_gh_failing_mock
    export GITHUB_TOKEN='test-token'
    run --separate-stderr state_target_pending_pr_state '{"pending":{"pr":42,"sha":"abc123"}}'
    [ "$output" = "unknown" ]
    [[ $stderr == *"unresolved"* ]]

    unset GITHUB_TOKEN || true
    run --separate-stderr state_target_pending_pr_state '{"pending":{"pr":42,"sha":"abc123"}}'
    [ "$output" = "unknown" ]
    [[ $stderr == *"unavailable"* ]]
}

@test "state_target_apply_merged_pending promotes pending.sha only for a MERGED pending PR" {
    local state='{"last_sha":"old","pending":{"pr":42,"sha":"new"}}'
    run --separate-stderr state_target_apply_merged_pending "${state}" "MERGED"
    [ "$(jq -r '.last_sha' <<< "${output}")" = "new" ]
    [ "$(jq -r 'has("pending")' <<< "${output}")" = "false" ]
    for fact in OPEN CLOSED unknown none; do
        run --separate-stderr state_target_apply_merged_pending "${state}" "${fact}"
        [ "$output" = "${state}" ]
    done
}

# make_last_sha_repo: create a repository with 3 commits in BATS_TEST_TMPDIR/repo
make_last_sha_repo() {
    REPO="${BATS_TEST_TMPDIR}/repo"
    git init -q "${REPO}"
    git -C "${REPO}" config user.email "test@example.com"
    git -C "${REPO}" config user.name "Test User"
    git -C "${REPO}" commit -q --allow-empty -m one
    git -C "${REPO}" commit -q --allow-empty -m two
    git -C "${REPO}" commit -q --allow-empty -m three
}

@test "state_target_detect_scope is range with a stored last_sha and all on a first run" {
    run state_target_detect_scope '{"last_sha":"abc123"}'
    [ "$output" = "range" ]
    run state_target_detect_scope '{}'
    [ "$output" = "all" ]
    run state_target_detect_scope '{"last_sha":"","outcome":"error"}'
    [ "$output" = "all" ]
}

@test "state_target_last_sha falls back to HEAD~10 for an unreachable sha when verifying" {
    local expected
    make_last_sha_repo
    expected="$(git -C "${REPO}" rev-list --max-parents=0 HEAD | head -1)"
    run --separate-stderr bash -c "cd '${REPO}' && source '$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh' && state_target_last_sha '{\"last_sha\":\"deadbeefdeadbeefdeadbeefdeadbeefdeadbeef\"}' HEAD true"
    [ "$status" -eq 0 ]
    [ "$output" = "${expected}" ]
    [[ $stderr == *"::warning::"* ]]
    [[ $stderr == *"deadbeef"* ]]
}

@test "state_target_last_sha keeps a reachable sha when verifying" {
    local sha
    make_last_sha_repo
    sha="$(git -C "${REPO}" rev-parse HEAD~1)"
    run --separate-stderr bash -c "cd '${REPO}' && source '$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh' && state_target_last_sha '{\"last_sha\":\"${sha}\"}' HEAD true"
    [ "$status" -eq 0 ]
    [ "$output" = "${sha}" ]
    [ -z "$stderr" ]
}

@test "state_target_last_sha returns the stored sha without verification by default" {
    make_last_sha_repo
    run --separate-stderr bash -c "cd '${REPO}' && source '$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh' && state_target_last_sha '{\"last_sha\":\"deadbeef\"}' HEAD"
    [ "$status" -eq 0 ]
    [ "$output" = "deadbeef" ]
}

@test "state_target_last_sha resolves the fallback from the given head commit and never switches the checkout" {
    local head expected orig
    make_last_sha_repo
    orig="$(git -C "${REPO}" rev-parse --abbrev-ref HEAD)"
    git -C "${REPO}" checkout -q -b side
    git -C "${REPO}" commit -q --allow-empty -m side
    head="$(git -C "${REPO}" rev-parse HEAD)"
    expected="$(git -C "${REPO}" rev-list --max-parents=0 HEAD | head -1)"
    git -C "${REPO}" checkout -q -
    git -C "${REPO}" branch -q stale "${head}"
    run --separate-stderr bash -c "cd '${REPO}' && source '$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh' && state_target_last_sha '{}' '${head}' && echo && git rev-parse --abbrev-ref HEAD"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "${expected}" ]
    [ "${lines[1]}" = "${orig}" ]
}

@test "state_target_open_rejections_prompt drops entries with an unexpected shape" {
    local value
    for value in '[1]' '{"a":1}' '"text"' '[]' 'null'; do
        run state_target_open_rejections_prompt "{\"open_rejections\":${value}}"
        [ "$status" -eq 0 ]
        [ -z "$output" ]
    done
    run state_target_open_rejections_prompt '{"open_rejections":[1,{"files":"a.sh","issue":"i","fix":"f"},{"attempt":2,"files":["b.sh"],"issue":"j","fix":"g"}]}'
    [ "$status" -eq 0 ]
    [[ ${output} == *"**Files:** not specified"* ]]
    [[ ${output} == *"### Attempt 2"*"**Files:** b.sh"* ]]
}
