#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154
bats_require_minimum_version 1.5.0

# Tests for scripts/self/ci/pin_config_actions_lock.sh
#
# Use cases:
# - --help exits successfully and an unknown option exits with an error
# - a tag missing on origin is refused before any file is edited
# - the tag defaults to the latest v-prefixed tag
# - config composite action refs are rewritten whatever their form (list item, own line under a name, SHA with or without a comment)
# - reusable workflow calls and workflows without a config composite action keep their refs, but every workflow is passed to gh actions-lock (onboarding)
# - the lockfile is re-pinned and verified, and only the targets and the lockfile are committed
# - --dry-run edits nothing, --no-push keeps the commit local, and a normal run pushes
# - --dry-run and --no-push leave the branch alone; a pushing run rebases onto origin first, so a commit that landed on origin meanwhile does not reject the push
# - a workflow set already on the tag produces no commit
# - a missing tool is reported before anything is edited
# - an empty workflows directory ends successfully without changes
# - a failing lockfile step aborts before the commit and says the files stay modified
# - a ref that cannot be set to the tag (quoted ref) fails before the lockfile is touched
# - a trailing space after a ref is rewritten, and a commented-out mention of an action path is ignored
# - uncommitted edits in a target workflow are refused, and pre-staged unrelated files stay out of the commit

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/gh_mock.bash"

LOCK_SCRIPT="$(bats_workspace_root)/scripts/self/ci/pin_config_actions_lock.sh"

setup() {
    command -v perl > /dev/null 2>&1 || skip "perl is not installed"
    git_test_repo_setup
    ORIGIN="${BATS_TEST_TMPDIR}/origin.git"
    CALL_LOG="${BATS_TEST_TMPDIR}/gh.log"
    mkdir -p "${GIT_TEST_REPO}/.github/workflows"
    : > "${CALL_LOG}"
    export CALL_LOG
    git init -q --bare -b main "${ORIGIN}"
    cat > "${GIT_TEST_REPO}/.github/workflows/on-config.yaml" << 'EOF'
jobs:
  a:
    steps:
      - uses: y-miyazaki/config/.github/actions/one@v1.0.0
      - uses: y-miyazaki/config/.github/actions/two@9b82ebc60914c05f631ebed67b0b60d4b96276bc # v1.0.0
      - uses: actions/checkout@v7.0.1
      - name: Own line
        uses: y-miyazaki/config/.github/actions/three@2958275635947d0ca60ac1be294d20dc9bea8060
  b:
    uses: y-miyazaki/config/.github/workflows/ci-x.yaml@9b82ebc60914c05f631ebed67b0b60d4b96276bc # v1.0.0
EOF
    cat > "${GIT_TEST_REPO}/.github/workflows/on-plain.yaml" << 'EOF'
jobs:
  a:
    steps:
      - uses: actions/checkout@v7.0.1
      - run: echo y-miyazaki/config/.github/actions/mentioned@v1.0.0
EOF
    git_test_repo_commit "init"
    git_test_repo_git remote add origin "${ORIGIN}"
    git_test_repo_git branch -M main
    git_test_repo_git tag v1.0.0
    git_test_repo_git tag v1.1.0
    git_test_repo_git push -q origin main v1.0.0 v1.1.0
    mock_gh_setup
    write_gh_mock
}

teardown() {
    mock_gh_teardown
}

# write_gh_mock: Install a gh mock that logs its arguments; --no-interactive writes the lockfile and GH_VERIFY_FAIL=1 fails --verify
write_gh_mock() {
    mock_gh_write << EOF
#!/usr/bin/env bash
echo "\$*" >> "${CALL_LOG}"
case "\$2" in
    --no-interactive) echo locked > .github/workflows/actions.lock ;;
    --verify) [[ -z "\${GH_VERIFY_FAIL:-}" ]] || exit 1 ;;
esac
exit 0
EOF
}

# run_lock: Run the script in the test repository (the gh mock is first on PATH)
run_lock() {
    git_test_repo_run "bash '${LOCK_SCRIPT}' $*"
}

@test "--dry-run edits nothing" {
    run_lock v1.1.0 --dry-run
    [ "$status" -eq 0 ]
    [[ $output == *"[dry-run]"* ]]
    [[ $output == *".github/workflows/on-config.yaml"* ]]
    [[ $output == *".github/workflows/on-plain.yaml"* ]]
    run git_test_repo_git status --porcelain
    [ -z "$output" ]
    run ! grep -q "no-interactive" "${CALL_LOG}"
}

@test "--help exits successfully and an unknown option fails" {
    run bash "${LOCK_SCRIPT}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"pin_config_actions_lock.sh"* ]]
    run bash "${LOCK_SCRIPT}" --unknown-option
    [ "$status" -eq 1 ]
    [[ $output == *"Unknown option"* ]]
}

@test "a failing lockfile step aborts before the commit and says the files stay modified" {
    local head_before
    head_before="$(git_test_repo_git rev-parse HEAD)"
    GH_VERIFY_FAIL=1 run_lock v1.1.0 --no-push
    [ "$status" -ne 0 ]
    [[ $output == *"stay modified"* ]]
    [ "$(git_test_repo_git rev-parse HEAD)" = "${head_before}" ]
}

@test "a missing tool is reported before anything is edited" {
    local bin="${BATS_TEST_TMPDIR}/nogh" tool
    mkdir -p "${bin}"
    for tool in git perl; do
        ln -s "$(command -v "${tool}")" "${bin}/${tool}"
    done
    run env PATH="${bin}" "$(command -v bash)" -c "command -v gh"
    [ "$status" -ne 0 ]
    run --separate-stderr bash -c "cd '${GIT_TEST_REPO}' && PATH='${bin}' '$(command -v bash)' '${LOCK_SCRIPT}' v1.1.0 --no-push"
    [ "$status" -eq 1 ]
    [[ $stderr == *"Required command not found: gh"* ]]
    run git_test_repo_git status --porcelain
    [ -z "$output" ]
}

@test "a normal run pushes the commit and --no-push keeps it local" {
    run_lock v1.1.0 --no-push
    [ "$status" -eq 0 ]
    [ "$(git -C "${ORIGIN}" rev-parse main)" != "$(git_test_repo_git rev-parse HEAD)" ]
    run_lock v1.0.0
    [ "$status" -eq 0 ]
    [ "$(git -C "${ORIGIN}" rev-parse main)" = "$(git_test_repo_git rev-parse HEAD)" ]
}

@test "a pushing run rebases onto origin before committing" {
    local other="${BATS_TEST_TMPDIR}/other"
    git clone -q "${ORIGIN}" "${other}"
    printf 'x\n' > "${other}/other.txt"
    git -C "${other}" add other.txt
    git -C "${other}" -c user.name=t -c user.email=t@example.com commit -q -m "other"
    git -C "${other}" push -q origin HEAD:main
    run_lock v1.1.0
    [ "$status" -eq 0 ]
    [ "$(git -C "${ORIGIN}" rev-parse main)" = "$(git_test_repo_git rev-parse HEAD)" ]
    git_test_repo_git log --format=%s | grep -qx "other"
}

@test "--dry-run and --no-push do not rebase" {
    local other="${BATS_TEST_TMPDIR}/other"
    git clone -q "${ORIGIN}" "${other}"
    printf 'x\n' > "${other}/other.txt"
    git -C "${other}" add other.txt
    git -C "${other}" -c user.name=t -c user.email=t@example.com commit -q -m "other"
    git -C "${other}" push -q origin HEAD:main
    local before
    before="$(git_test_repo_git rev-parse HEAD)"
    run_lock v1.1.0 --dry-run
    [ "$status" -eq 0 ]
    [ "$(git_test_repo_git rev-parse HEAD)" = "${before}" ]
    run_lock v1.1.0 --no-push
    [ "$status" -eq 0 ]
    git_test_repo_git log --format=%s | grep -qvx "other"
    [ "$(git_test_repo_git rev-list --count HEAD..origin/main)" -eq 1 ]
}

@test "a ref that cannot be set to the tag fails before the lockfile is touched" {
    sed -i 's#uses: y-miyazaki/config/.github/actions/one@v1.0.0#uses: "y-miyazaki/config/.github/actions/one@v1.0.0"#' "${GIT_TEST_REPO}/.github/workflows/on-config.yaml"
    git_test_repo_git commit -q -am "quote the ref"
    run_lock v1.1.0 --no-push
    [ "$status" -eq 1 ]
    [[ $output == *"Could not set v1.1.0"* ]]
    run ! grep -q "no-interactive" "${CALL_LOG}"
}

@test "a tag missing on origin is refused before any file is edited" {
    run_lock v9.9.9 --no-push
    [ "$status" -eq 1 ]
    [[ $output == *"does not exist on origin"* ]]
    run git_test_repo_git status --porcelain
    [ -z "$output" ]
}

@test "a trailing space is rewritten and a commented-out mention is ignored" {
    local wf="${GIT_TEST_REPO}/.github/workflows/on-config.yaml"
    sed -i 's#actions/one@v1.0.0#actions/one@v1.0.0   #' "${wf}"
    echo '      # - uses: y-miyazaki/config/.github/actions/old@v0.0.1' >> "${wf}"
    git_test_repo_git commit -q -am "edge cases"
    run_lock v1.1.0 --no-push
    [ "$status" -eq 0 ]
    grep -qxF '      - uses: y-miyazaki/config/.github/actions/one@v1.1.0' "${wf}"
    grep -qxF '      # - uses: y-miyazaki/config/.github/actions/old@v0.0.1' "${wf}"
}

@test "a workflow already on the tag produces no commit" {
    run_lock v1.0.0 --no-push
    [ "$status" -eq 0 ]
    local head_before
    head_before="$(git_test_repo_git rev-parse HEAD)"
    run_lock v1.0.0 --no-push
    [ "$status" -eq 0 ]
    [[ $output == *"Nothing to commit"* ]]
    [ "$(git_test_repo_git rev-parse HEAD)" = "${head_before}" ]
}

@test "an empty workflows directory ends successfully without changes" {
    git_test_repo_git rm -q .github/workflows/on-config.yaml .github/workflows/on-plain.yaml
    git_test_repo_git commit -q -m "drop"
    run_lock v1.1.0 --no-push
    [ "$status" -eq 0 ]
    [[ $output == *"No workflow found under .github/workflows"* ]]
    run git_test_repo_git status --porcelain
    [ -z "$output" ]
}

@test "files that were staged beforehand stay out of the commit" {
    echo stray > "${GIT_TEST_REPO}/stray.txt"
    git_test_repo_git add stray.txt
    run_lock v1.1.0 --no-push
    [ "$status" -eq 0 ]
    run git_test_repo_git show --name-only --format=%s HEAD
    [[ $output != *"stray.txt"* ]]
    run git_test_repo_git diff --cached --name-only
    [ "$output" = "stray.txt" ]
}

@test "only config composite action refs are rewritten and committed with the lockfile" {
    run_lock v1.1.0 --no-push
    [ "$status" -eq 0 ]
    local wf="${GIT_TEST_REPO}/.github/workflows/on-config.yaml"
    grep -qxF '      - uses: y-miyazaki/config/.github/actions/one@v1.1.0' "${wf}"
    grep -qxF '      - uses: y-miyazaki/config/.github/actions/two@v1.1.0' "${wf}"
    grep -qxF '        uses: y-miyazaki/config/.github/actions/three@v1.1.0' "${wf}"
    grep -qxF '      - uses: actions/checkout@v7.0.1' "${wf}"
    grep -q 'ci-x.yaml@9b82ebc60914c05f631ebed67b0b60d4b96276bc # v1.0.0' "${wf}"
    grep -qxF '      - run: echo y-miyazaki/config/.github/actions/mentioned@v1.0.0' "${GIT_TEST_REPO}/.github/workflows/on-plain.yaml"
    grep -qx "actions-lock --no-interactive .github/workflows/on-config.yaml .github/workflows/on-plain.yaml" "${CALL_LOG}"
    grep -qx "actions-lock --verify .github/workflows/on-config.yaml .github/workflows/on-plain.yaml" "${CALL_LOG}"
    run git_test_repo_git show --name-only --format=%s HEAD
    [[ ${lines[0]} == "chore: lock config actions to v1.1.0" ]]
    [[ $output == *".github/workflows/actions.lock"* ]]
    [[ $output == *".github/workflows/on-config.yaml"* ]]
    [[ $output != *"on-plain.yaml"* ]]
}

@test "the tag defaults to the latest v-prefixed tag" {
    run_lock --no-push
    [ "$status" -eq 0 ]
    grep -qxF '      - uses: y-miyazaki/config/.github/actions/one@v1.1.0' "${GIT_TEST_REPO}/.github/workflows/on-config.yaml"
}

@test "uncommitted edits in a target workflow are refused" {
    echo "# edit" >> "${GIT_TEST_REPO}/.github/workflows/on-config.yaml"
    run_lock v1.1.0 --no-push
    [ "$status" -eq 1 ]
    [[ $output == *"Uncommitted changes"* ]]
    run ! grep -q "no-interactive" "${CALL_LOG}"
}
