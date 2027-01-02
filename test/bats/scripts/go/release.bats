#!/usr/bin/env bats
# shellcheck disable=SC2016 # mock bodies expand when the mock runs

# Tests for scripts/go/release.sh
#
# Use cases:
# - the latest tag's patch number goes up by one in the documents and Go sources, which are committed, pushed and released
# - go.mod, CHANGELOG.md and longer version numbers are left as they are
# - --dry-run changes nothing
# - a dirty tree, another branch, a stale branch or a bad version stops before any change

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

RELEASE_SCRIPT="$(bats_workspace_root)/scripts/go/release.sh"

setup() {
    export CALLS="${BATS_TEST_TMPDIR}/calls" GIT_CONFIG_GLOBAL="${BATS_TEST_TMPDIR}/gitconfig" GIT_CONFIG_NOSYSTEM=1
    printf '%s\n' '[user]' 'name = t' 'email = t@example.com' > "${GIT_CONFIG_GLOBAL}"
    : > "${CALLS}"
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    printf '%s\n' '#!/bin/bash' 'echo "$*" >> "${CALLS}"' > "${BATS_TEST_TMPDIR}/bin/gh"
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"

    git init -q --bare -b main "${BATS_TEST_TMPDIR}/origin.git"
    git clone -q "${BATS_TEST_TMPDIR}/origin.git" "${BATS_TEST_TMPDIR}/repo" 2> /dev/null
    cd "${BATS_TEST_TMPDIR}/repo" || return 1
    git checkout -q -b main
    mkdir -p cmd/app .github/workflows
    echo 'version = "v1.0.9"' > cmd/app/main.go
    echo 'use v1.0.9, not v1.0.90 or v11.0.9' > README.md
    echo 'require example.com/x v1.0.9' > go.mod
    echo '## v1.0.9' > CHANGELOG.md
    touch .github/workflows/on-cd-go-releaser.yaml
    git add -A
    git commit -q -m init
    git tag v1.0.9
    git push -q origin main --tags
}

@test "patch release updates the versions, pushes and starts the release workflow" {
    run bash "${RELEASE_SCRIPT}"
    [ "${status}" -eq 0 ]
    [ "$(cat cmd/app/main.go)" = 'version = "v1.0.10"' ]
    [ "$(cat README.md)" = 'use v1.0.10, not v1.0.90 or v11.0.9' ]
    [ "$(cat go.mod)" = 'require example.com/x v1.0.9' ]
    [ "$(cat CHANGELOG.md)" = '## v1.0.9' ]
    [ "$(git rev-parse HEAD)" = "$(git -C "${BATS_TEST_TMPDIR}/origin.git" rev-parse main)" ]
    [ "$(cat "${CALLS}")" = 'api -X POST repos/{owner}/{repo}/actions/workflows/on-cd-go-releaser.yaml/dispatches -f ref=main -f inputs[version]=v1.0.10' ]
}

@test "dry run changes nothing" {
    local head
    head=$(git rev-parse HEAD)
    run bash "${RELEASE_SCRIPT}" --dry-run v2.0.0
    [ "${status}" -eq 0 ]
    [[ ${output} == *"v1.0.9 -> v2.0.0"* ]]
    [ "$(git rev-parse HEAD)" = "${head}" ]
    [ -z "$(git status --porcelain)" ]
    [ ! -s "${CALLS}" ]
}

@test "bad input or state stops before any change" {
    local head
    head=$(git rev-parse HEAD)
    run bash "${RELEASE_SCRIPT}" 1.0.10
    [ "${status}" -ne 0 ]
    run bash "${RELEASE_SCRIPT}" v1.0.9
    [ "${status}" -ne 0 ]
    run bash "${RELEASE_SCRIPT}" --bogus
    [ "${status}" -ne 0 ]
    echo dirty >> README.md
    run bash "${RELEASE_SCRIPT}"
    [ "${status}" -ne 0 ]
    git checkout -q README.md
    git checkout -q -b other
    run bash "${RELEASE_SCRIPT}"
    [ "${status}" -ne 0 ]
    git checkout -q main
    git commit -q --allow-empty -m local
    run bash "${RELEASE_SCRIPT}"
    [ "${status}" -ne 0 ]
    [ "$(git rev-parse HEAD~1)" = "${head}" ]
    [ ! -s "${CALLS}" ]
}

@test "a repository without a release tag says why it stops" {
    git tag -d v1.0.9 > /dev/null
    git push -q origin :refs/tags/v1.0.9
    run bash "${RELEASE_SCRIPT}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"No vX.Y.Z tag"* ]]
    [ ! -s "${CALLS}" ]
}

@test "a repository with only the old workflow name stops before any change" {
    git mv .github/workflows/on-cd-go-releaser.yaml .github/workflows/on-cd-wd-go-releaser.yaml
    git commit -q -m rename
    git push -q origin main
    run bash "${RELEASE_SCRIPT}"
    [ "${status}" -ne 0 ]
    [[ ${output} == *"No .github/workflows/on-cd-go-releaser.yaml"* ]]
    [ ! -s "${CALLS}" ]
}
