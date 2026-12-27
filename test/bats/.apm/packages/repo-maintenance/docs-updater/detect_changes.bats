#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/repo-maintenance/.apm/skills/docs-updater/scripts/detect_changes.sh

# Use cases:
# - detect_changes range scope lists changed_files for .apm package source edits
# - detect_changes range scope lists changed_files for .github workflow edits
# - detect_changes range scope asserts exact changed_files for github workflow edits
# - detect_changes range scope includes affected docs and site config when workflows change
# - detect_changes range scope skips when only markdown files change
# - detect_changes --paths keeps only candidate docs inside the paths and globs
# - detect_changes --paths without a value returns error JSON exit 1
# - detect_changes range scope records scannable path renames in renamed_files
# - detect_changes range scope excludes agent directory renames from renamed_files
# - detect_changes range scope excludes env paths from changed_files
# - detect_changes emits error JSON when jq is missing
# - detect_changes honors DOCS_UPDATER_DOCS_ROOT and DOCS_UPDATER_SITE_CONFIG
# - detect_changes range scope includes affected docs when markdown is renamed
# - detect_changes range scope records cross-zone renames between agent and scannable paths
# - trim_whitespace and append_unique_doc helpers behave for loop discovery
# - detect_changes loop globs include affected docs when markdown is deleted
# - detect_changes rejects range scope without since ref
# - detect_changes rejects range scope when since is not a commit
# - detect_changes range scope keeps a changed file with a non-ASCII path
# - detect_changes includes DOCS_UPDATER_EXTRA_FILES in affected_docs
# - detect_changes loop range without globs discovers scannable markdown excluding agents
# - detect_changes validates ok response format on workspace repo with loop globs
# - detect_changes all scope enumerates candidate docs without code changes
# - detect_changes all scope honors DOCS_UPDATER_DOC_GLOBS filter
# - detect_changes staged scope still skips when only markdown changes
# - detect_changes defaults to staged scope when invoked without arguments

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DETECT_SCRIPT="$(apm_skill_script_path docs-updater detect_changes.sh)"

setup() {
    bats_source_apm_skill docs-updater detect_changes.sh
}

@test "detect_changes range scope lists changed_files for apm package source edits" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.apm/packages/common/.apm/skills/foo" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf '%s\n' '---' 'name: foo' '---' > "${GIT_TEST_REPO}/.apm/packages/common/.apm/skills/foo/SKILL.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '\nMore skill content\n' >> "${GIT_TEST_REPO}/.apm/packages/common/.apm/skills/foo/SKILL.md"
    git -C "${GIT_TEST_REPO}" add .apm/packages/common/.apm/skills/foo/SKILL.md
    git -C "${GIT_TEST_REPO}" commit -q -m "skill: update foo"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    local result="${output}"
    run jq -e '.status == "ok"' <<< "${result}"
    [ "$status" -eq 0 ]
    [[ ${result} == *'.apm/packages/common/.apm/skills/foo/SKILL.md'* ]]
}

@test "detect_changes range scope lists changed_files for github workflow edits" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.github/workflows" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'name: ci\n' > "${GIT_TEST_REPO}/.github/workflows/ci.yaml"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '  concurrency: test\n' >> "${GIT_TEST_REPO}/.github/workflows/ci.yaml"
    git -C "${GIT_TEST_REPO}" add .github/workflows/ci.yaml
    git -C "${GIT_TEST_REPO}" commit -q -m "ci: update workflow"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    local result="${output}"
    run jq -e '.status == "ok"' <<< "${result}"
    [ "$status" -eq 0 ]
    [[ ${result} == *'.github/workflows/ci.yaml'* ]]
}

@test "detect_changes range scope asserts exact changed_files for github workflow edits" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.github/workflows" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'name: ci\n' > "${GIT_TEST_REPO}/.github/workflows/ci.yaml"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '  concurrency: test\n' >> "${GIT_TEST_REPO}/.github/workflows/ci.yaml"
    git -C "${GIT_TEST_REPO}" add .github/workflows/ci.yaml
    git -C "${GIT_TEST_REPO}" commit -q -m "ci: update workflow"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.changed_files | length) == 1
        and .changed_files[0] == ".github/workflows/ci.yaml"
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope includes affected docs when workflows change" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.github/workflows" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'site_name: Test\n' > "${GIT_TEST_REPO}/mkdocs.yml"
    printf 'name: ci\n' > "${GIT_TEST_REPO}/.github/workflows/ci.yaml"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '  concurrency: test\n' >> "${GIT_TEST_REPO}/.github/workflows/ci.yaml"
    git -C "${GIT_TEST_REPO}" add .github/workflows/ci.yaml
    git -C "${GIT_TEST_REPO}" commit -q -m "ci: update workflow"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.affected_docs | index("docs/index.md")) != null
        and (.affected_docs | index("mkdocs.yml")) != null
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope excludes agent directory renames from renamed_files" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.agents/skills/foo" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'skill\n' > "${GIT_TEST_REPO}/.agents/skills/foo/SKILL.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" mv .agents/skills/foo/SKILL.md .agents/skills/foo/SKILL2.md
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: rename agent skill"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == true
        and (.renamed_files | length) == 0
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope includes affected docs when markdown is renamed" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Old\n' > "${GIT_TEST_REPO}/docs/old.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" mv docs/old.md docs/new.md
    git -C "${GIT_TEST_REPO}" commit -q -m "docs: rename page"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.renamed_files | length) == 1
        and .renamed_files[0] == "docs/old.md->docs/new.md"
        and (.affected_docs | length) > 0
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope records scannable path renames in renamed_files" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/src" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'package main\n' > "${GIT_TEST_REPO}/src/app.go"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" mv src/app.go src/main.go
    git -C "${GIT_TEST_REPO}" commit -q -m "refactor: rename app"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and (.renamed_files | length) == 1
        and .renamed_files[0] == "src/app.go->src/main.go"
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope records cross-zone rename from agent path to scannable markdown" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.agents/skills/foo" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'skill\n' > "${GIT_TEST_REPO}/.agents/skills/foo/SKILL.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" mv .agents/skills/foo/SKILL.md docs/from-agent.md
    git -C "${GIT_TEST_REPO}" commit -q -m "docs: move skill to docs"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.renamed_files | length) == 1
        and .renamed_files[0] == ".agents/skills/foo/SKILL.md->docs/from-agent.md"
        and (.changed_files | index("docs/from-agent.md")) != null
        and (.affected_docs | length) > 0
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope records cross-zone rename from scannable markdown to agent path" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.agents/skills/foo" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf '# Old\n' > "${GIT_TEST_REPO}/docs/old.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" mv docs/old.md .agents/skills/foo/SKILL.md
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: move doc to agent"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.renamed_files | length) == 1
        and .renamed_files[0] == "docs/old.md->.agents/skills/foo/SKILL.md"
        and (.deleted_files | index("docs/old.md")) != null
        and (.affected_docs | length) > 0
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope excludes env paths from changed_files" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.env/common" "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'local-only\n' > "${GIT_TEST_REPO}/.env/common/local.env"
    git -C "${GIT_TEST_REPO}" add docs/index.md
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf 'updated\n' > "${GIT_TEST_REPO}/.env/common/local.env"
    git -C "${GIT_TEST_REPO}" add -f .env/common/local.env
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: touch env"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and (.changed_files | index(".env/common/local.env")) == null
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes emits error JSON when jq is missing" {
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

    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    run env PATH="${fakebin}" bash "${DETECT_SCRIPT}" --scope all
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and (.message | contains("Missing required tools"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes honors DOCS_UPDATER_DOCS_ROOT and DOCS_UPDATER_SITE_CONFIG" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/guides" "${GIT_TEST_REPO}/src"
    printf '# Guide\n' > "${GIT_TEST_REPO}/guides/index.md"
    printf 'package main\n' > "${GIT_TEST_REPO}/src/app.go"
    printf 'site_name: Test\n' > "${GIT_TEST_REPO}/site.yml"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '\n' >> "${GIT_TEST_REPO}/src/app.go"
    git -C "${GIT_TEST_REPO}" add src/app.go
    git -C "${GIT_TEST_REPO}" commit -q -m "feat: update app"
    git_test_repo_run "env DOCS_UPDATER_DOCS_ROOT='guides' DOCS_UPDATER_SITE_CONFIG='site.yml' bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.affected_docs | index("guides/index.md")) != null
        and (.affected_docs | index("site.yml")) != null
        and (.affected_docs | index("docs/index.md")) == null
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes range scope skips when only markdown files change" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '\nMore docs\n' >> "${GIT_TEST_REPO}/docs/index.md"
    git -C "${GIT_TEST_REPO}" add docs/index.md
    git -C "${GIT_TEST_REPO}" commit -q -m "docs: expand index"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '.skip == true and .affected_docs == []' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes defaults to staged scope when invoked without arguments" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs" "${GIT_TEST_REPO}/src"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'package main\n' > "${GIT_TEST_REPO}/src/app.go"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    printf '\n' >> "${GIT_TEST_REPO}/src/app.go"
    git -C "${GIT_TEST_REPO}" add src/app.go
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '.status == "ok" and .scope == "staged" and .skip == false' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "trim_whitespace removes leading and trailing spaces" {
    result="$(trim_whitespace '  hello world  ')"
    [ "${result}" = "hello world" ]
}

@test "append_unique_doc adds existing paths once" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Doc\n' > "${GIT_TEST_REPO}/docs/index.md"
    git -C "${GIT_TEST_REPO}" add docs/index.md
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    pushd "${GIT_TEST_REPO}" > /dev/null || return 1
    AFFECTED_DOCS=()
    append_unique_doc "docs/index.md"
    append_unique_doc "docs/index.md"
    [ "${#AFFECTED_DOCS[@]}" -eq 1 ]
    [ "${AFFECTED_DOCS[0]}" = "docs/index.md" ]
    popd > /dev/null || return 1
}

@test "detect_changes loop globs include affected docs when markdown is deleted" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Old\n' > "${GIT_TEST_REPO}/docs/legacy.md"
    printf '# Keep\n' > "${GIT_TEST_REPO}/docs/index.md"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" rm docs/legacy.md
    git -C "${GIT_TEST_REPO}" commit -q -m "docs: remove legacy page"
    git_test_repo_run "env DOCS_UPDATER_DOC_GLOBS='docs/**/*.md' bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    local result="${output}"
    run jq -e '.skip == false' <<< "${result}"
    [ "$status" -eq 0 ]
    [[ ${result} == *"docs/index.md"* ]]
    [[ ${result} == *'"deleted_files":'* ]] || [[ ${result} == *'"deleted_files":'* ]]
    [[ ${result} == *"docs/legacy.md"* ]]
}

@test "detect_changes range scope keeps a non-ASCII path in changed_files" {
    git_test_repo_setup
    git_test_repo_commit "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    git -C "${GIT_TEST_REPO}" config core.quotePath true
    mkdir -p "${GIT_TEST_REPO}/scripts"
    printf 'echo x\n' > "${GIT_TEST_REPO}/scripts/日本.sh"
    git -C "${GIT_TEST_REPO}" add -A
    git -C "${GIT_TEST_REPO}" commit -q -m "feat: add"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    jq -e '.changed_files | index("scripts/日本.sh") != null' <<< "${output}"
}

@test "detect_changes rejects range scope when since is not a commit" {
    git_test_repo_setup
    git_test_repo_commit "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since 1111111111111111111111111111111111111111"
    [ "$status" -eq 1 ]
    assert_detect_changes_error_json "${output}" "--since is not a commit"
}

@test "detect_changes rejects range scope without since ref" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range"
    [ "$status" -eq 1 ]
    assert_detect_changes_error_json "${output}" "requires --since"
}

@test "detect_changes includes DOCS_UPDATER_EXTRA_FILES in affected_docs" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf 'site_name: Test\n' > "${GIT_TEST_REPO}/mkdocs.yml"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '\n' >> "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add file.txt
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: touch file"
    git_test_repo_run "env DOCS_UPDATER_DOC_GLOBS='docs/**/*.md' DOCS_UPDATER_EXTRA_FILES='mkdocs.yml' bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.affected_docs | index("mkdocs.yml")) != null
        and (.affected_docs | index("docs/index.md")) != null
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes loop range without globs discovers scannable markdown excluding agents" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.apm/packages/foo/.apm/skills/foo" \
        "${GIT_TEST_REPO}/.agents/skills/foo" \
        "${GIT_TEST_REPO}/src"
    cat > "${GIT_TEST_REPO}/.apm/packages/foo/.apm/skills/foo/SKILL.md" << 'EOF'
---
name: foo
---
EOF
    printf 'skill\n' > "${GIT_TEST_REPO}/.agents/skills/foo/SKILL.md"
    printf 'package main\n' > "${GIT_TEST_REPO}/src/app.go"
    touch "${GIT_TEST_REPO}/file.txt"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    local base
    base="$(git -C "${GIT_TEST_REPO}" rev-parse HEAD)"
    printf '\n' >> "${GIT_TEST_REPO}/src/app.go"
    git -C "${GIT_TEST_REPO}" add src/app.go
    git -C "${GIT_TEST_REPO}" commit -q -m "feat: update app"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range --since '${base}'"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .skip == false
        and (.affected_docs | index(".apm/packages/foo/.apm/skills/foo/SKILL.md")) != null
        and (.affected_docs | index(".agents/skills/foo/SKILL.md")) == null
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes validates ok response format on workspace repo with loop globs" {
    local workspace since_ref json

    workspace="$(bats_workspace_root)"
    if ! since_ref="$(bats_resolve_since_ref "${workspace}")"; then
        skip "not enough git history for relative since ref"
    fi

    run bash -c "cd '${workspace}' && env DOCS_UPDATER_DOC_GLOBS='docs/**/*.md,README.md' bash '${DETECT_SCRIPT}' --scope range --since '${since_ref}'"
    [ "$status" -eq 0 ]
    json="${output}"
    assert_detect_changes_ok_json "${json}" "range" "${since_ref}"
    run jq -e --arg since_ref "${since_ref}" '.commit_range == ($since_ref + "..HEAD")' <<< "${json}"
    [ "$status" -eq 0 ]
}

@test "detect_changes all scope enumerates candidate docs without code changes" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs" "${GIT_TEST_REPO}/src"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf '# More\n' > "${GIT_TEST_REPO}/docs/guide.md"
    printf 'package main\n' > "${GIT_TEST_REPO}/src/main.go"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and .scope == "all"
        and .commit_range == "all"
        and .skip == false
        and (.changed_files | length) == 0
        and (.deleted_files | length) == 0
        and (.renamed_files | length) == 0
        and (.affected_docs | index("docs/index.md") != null)
        and (.affected_docs | index("docs/guide.md") != null)
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes all scope honors DOCS_UPDATER_DOC_GLOBS filter" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs" "${GIT_TEST_REPO}/notes"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf '# Notes\n' > "${GIT_TEST_REPO}/notes/only.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git_test_repo_run "DOCS_UPDATER_DOC_GLOBS='docs/**' bash '${DETECT_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    run jq -e '
        .status == "ok"
        and (.affected_docs | index("docs/index.md") != null)
        and (.affected_docs | index("notes/only.md") == null)
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes staged scope still skips when only markdown changes" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    printf '\npara\n' >> "${GIT_TEST_REPO}/docs/index.md"
    git -C "${GIT_TEST_REPO}" add docs/index.md
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope staged"
    [ "$status" -eq 0 ]
    run jq -e '.status == "ok" and .skip == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes --paths keeps only candidate docs inside the paths and globs" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs/sub" "${GIT_TEST_REPO}/notes"
    printf '# Docs\n' > "${GIT_TEST_REPO}/docs/index.md"
    printf '# Sub\n' > "${GIT_TEST_REPO}/docs/sub/a.md"
    printf '# Notes\n' > "${GIT_TEST_REPO}/notes/only.md"
    git -C "${GIT_TEST_REPO}" add .
    git -C "${GIT_TEST_REPO}" commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope all --paths docs"
    [ "$status" -eq 0 ]
    run jq -e '(.affected_docs | sort) == ["docs/index.md", "docs/sub/a.md"]' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope all --paths 'notes/*.md,docs/sub'"
    run jq -e '(.affected_docs | sort) == ["docs/sub/a.md", "notes/only.md"]' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope all --paths nope"
    run jq -e '.affected_docs == []' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope all --paths ''"
    run jq -e '(.affected_docs | length) == 3' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_changes --paths without a value returns error JSON exit 1" {
    git_test_repo_setup
    git_test_repo_run "bash '${DETECT_SCRIPT}' --paths"
    [ "$status" -eq 1 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}
