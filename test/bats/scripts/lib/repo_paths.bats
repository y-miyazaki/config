#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/lib/repo_paths.sh

# Use cases:
# - repo_path_should_skip excludes agent and generated directories
# - repo_path_should_skip allows .apm package sources, .github, and root dotfiles
# - repo_path_should_skip excludes unknown dot-prefixed directories such as .env
# - repo_path_should_skip_base honors extra prune roots
# - repo_path_should_skip respects .gitignore in a git repository
# - repo_filter_paths drops excluded stdin paths
# - repo_filter_paths preserves .github paths from git-diff-shaped input (regression)
# - repo_path_should_skip returns expected status for dot directory exclusion paths
# - repo_emit_tracked_paths filters tracked files
# - repo_emit_tracked_paths emits non-ASCII paths unquoted (NUL-delimited git ls-files)
# - repo_append_find_prune_args builds a find prune predicate
# - repo_append_find_prune_args preserves github paths through repo_filter_paths
# - REPO_PATHS_EXTRA_PRUNES applies to skip and find prune consistently
# - REPO_PATHS_INCLUDE_AGENTS allows agent paths
# - REPO_PATHS_INCLUDE_GITIGNORED skips gitignore exclusion
# - REPO_PATHS_INCLUDE_BUILD_OUTPUT keeps dist/, build/, bin/ in skip and find prune while other exclusions stay
# - repo_apply_git_rename records both-scannable renames and cross-zone fallbacks
# - repo_path_should_skip excludes cursor and kiro root agent directories
# - repo_path_is_gitignored keeps separate cache entries for paths that differ only by separator
# - repo_path_is_gitignored does not change the caller's nounset option
# - repo_path_is_gitignored keeps earlier cache entries across calls
# - repo_path_is_gitignored returns 1 for an empty path
# - repo_emit_changed_paths emits modified, staged, and untracked files but not deleted, ignored, or unchanged ones
# - repo_emit_changed_paths applies the regex filter and scope paths
# - repo_emit_changed_paths re-bases absolute scopes onto the current directory
# - repo_emit_changed_paths emits nothing outside a git work tree
# - repo_emit_changed_paths reports both sides of a rename and resolves .. in scopes
# - repo_emit_changed_paths emits deleted files only when REPO_PATHS_INCLUDE_DELETED is true
# - repo_emit_changed_paths lists staged files in a repository without commits
# - repo_nearest_ancestor_with finds the nearest directory holding the marker or fails
# - repo_path_in_scope matches plain paths with descendants, globs (* crosses /, /**/ matches zero directories), and treats an empty scope as everything
# - repo_path_in_scope matches zero directories for a /**/ glob with a directory prefix
# - repo_filter_paths_by_scope keeps only stdin paths inside the scope

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel "scripts/lib/repo_paths.sh"
    REPO_FIXTURE="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${REPO_FIXTURE}/.agents/skills" \
        "${REPO_FIXTURE}/docs" \
        "${REPO_FIXTURE}/tmp"
    printf 'tracked\n' > "${REPO_FIXTURE}/docs/readme.md"
    printf 'ignored\n' > "${REPO_FIXTURE}/tmp/ignored.txt"
    printf 'agent\n' > "${REPO_FIXTURE}/.agents/skills/SKILL.md"
    printf 'tmp/\n' > "${REPO_FIXTURE}/.gitignore"
    bats_git_init_in_place "${REPO_FIXTURE}"
    bats_git_commit "${REPO_FIXTURE}" "init" docs/readme.md .gitignore
}

@test "REPO_PATHS_EXTRA_PRUNES excludes paths from skip and find prune" {
    local -a find_args=(.)
    local find_line

    REPO_PATHS_EXTRA_PRUNES="docs/report"
    run repo_path_should_skip "docs/report/2026-07-20.md"
    [ "$status" -eq 0 ]

    run repo_path_should_skip "docs/guide/overview.md"
    [ "$status" -eq 1 ]

    repo_append_find_prune_args find_args
    find_line="$(printf '%s\n' "${find_args[@]}")"
    [[ ${find_line} == *"./docs/report"* ]]
}

@test "REPO_PATHS_INCLUDE_AGENTS allows agent paths" {
    REPO_PATHS_INCLUDE_AGENTS=true
    run repo_path_should_skip ".agents/skills/SKILL.md"
    [ "$status" -eq 1 ]
}

@test "REPO_PATHS_INCLUDE_BUILD_OUTPUT allows dist build and bin paths only" {
    (
        cd "${REPO_FIXTURE}" || exit 1
        REPO_PATHS_INCLUDE_BUILD_OUTPUT=true
        for path in dist/app.zip build/out.jar bin/tool; do
            repo_path_should_skip "${path}" && exit 1
        done
        for path in node_modules/pkg/a.zip apm_modules/pkg/a.zip .agents/skills/a.zip; do
            repo_path_should_skip "${path}" || exit 1
        done
        exit 0
    )
}

@test "REPO_PATHS_INCLUDE_BUILD_OUTPUT keeps dist out of the find prune predicate" {
    local -a find_args=(.)

    REPO_PATHS_INCLUDE_BUILD_OUTPUT=true
    repo_append_find_prune_args find_args
    [[ " ${find_args[*]} " != *" ./dist "* ]]
    [[ " ${find_args[*]} " == *" ./node_modules "* ]]
}

@test "REPO_PATHS_INCLUDE_GITIGNORED allows gitignored paths" {
    (
        cd "${REPO_FIXTURE}" || exit 1
        REPO_PATHS_INCLUDE_GITIGNORED=true
        run repo_path_should_skip "tmp/ignored.txt"
        [ "$status" -eq 1 ]
    )
}

@test "repo_append_find_prune_args builds a find prune predicate" {
    local -a find_args=(.)
    local output

    repo_append_find_prune_args find_args
    find_args+=(-name '*.md' -type f -print)
    output="$(
        cd "${REPO_FIXTURE}" || exit 1
        find "${find_args[@]}" 2> /dev/null | sed 's|^\./||' | sort
    )"

    [[ ${output} == "docs/readme.md" ]]
    [[ ${output} != *".agents"* ]]
}

@test "repo_append_find_prune_args preserves github paths through repo_filter_paths" {
    local -a find_args=(.)
    local output

    mkdir -p "${REPO_FIXTURE}/.github/workflows"
    printf 'workflow\n' > "${REPO_FIXTURE}/.github/workflows/ci.yaml"
    repo_append_find_prune_args find_args
    find_args+=(-name '*.yaml' -type f -print)
    output="$(
        cd "${REPO_FIXTURE}" || exit 1
        find "${find_args[@]}" 2> /dev/null | sed 's|^\./||' | repo_filter_paths | sort
    )"

    [[ ${output} == ".github/workflows/ci.yaml" ]]
}

@test "repo_apply_git_rename appends changed_files for agent to scannable cross-zone rename" {
    local -a renamed=() deleted=() changed=()

    repo_apply_git_rename ".agents/skills/foo/SKILL.md" "docs/new.md" renamed deleted changed
    [ "${#renamed[@]}" -eq 1 ]
    [ "${renamed[0]}" == ".agents/skills/foo/SKILL.md->docs/new.md" ]
    [ "${#deleted[@]}" -eq 0 ]
    [ "${#changed[@]}" -eq 1 ]
    [ "${changed[0]}" == "docs/new.md" ]
}

@test "repo_apply_git_rename appends deleted_files for scannable to agent cross-zone rename" {
    local -a renamed=() deleted=() changed=()

    repo_apply_git_rename "docs/old.md" ".agents/skills/foo/SKILL.md" renamed deleted changed
    [ "${#renamed[@]}" -eq 1 ]
    [ "${renamed[0]}" == "docs/old.md->.agents/skills/foo/SKILL.md" ]
    [ "${#deleted[@]}" -eq 1 ]
    [ "${deleted[0]}" == "docs/old.md" ]
    [ "${#changed[@]}" -eq 0 ]
}

@test "repo_apply_git_rename records both-scannable paths in renamed only" {
    local -a renamed=() deleted=() changed=()

    repo_apply_git_rename "src/app.go" "src/main.go" renamed deleted changed
    [ "${#renamed[@]}" -eq 1 ]
    [ "${renamed[0]}" == "src/app.go->src/main.go" ]
    [ "${#deleted[@]}" -eq 0 ]
    [ "${#changed[@]}" -eq 0 ]
}

@test "repo_emit_changed_paths applies the regex filter and scope paths" {
    mkdir -p "${REPO_FIXTURE}/a" "${REPO_FIXTURE}/b"
    printf 'x\n' > "${REPO_FIXTURE}/a/one.sh"
    printf 'x\n' > "${REPO_FIXTURE}/b/two.sh"
    printf 'x\n' > "${REPO_FIXTURE}/a/note.md"

    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths '\\.sh\$'"
    [ "$status" -eq 0 ]
    [ "$output" = $'a/one.sh\nb/two.sh' ]

    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths '\\.sh\$' ./a"
    [ "$status" -eq 0 ]
    [ "$output" = "a/one.sh" ]

    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths '\\.sh\$' a/one.sh"
    [ "$output" = "a/one.sh" ]
}

@test "repo_emit_changed_paths emits deleted files only when REPO_PATHS_INCLUDE_DELETED is true" {
    rm "${REPO_FIXTURE}/docs/readme.md"
    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths"
    [ -z "$output" ]
    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && REPO_PATHS_INCLUDE_DELETED=true repo_emit_changed_paths"
    [ "$output" = "docs/readme.md" ]
}

@test "repo_emit_changed_paths emits modified, staged, and untracked files but not deleted, ignored, or unchanged ones" {
    printf 'more\n' >> "${REPO_FIXTURE}/docs/readme.md"
    printf 'new\n' > "${REPO_FIXTURE}/docs/untracked.md"
    printf 'staged\n' > "${REPO_FIXTURE}/docs/staged.md"
    git -C "${REPO_FIXTURE}" add docs/staged.md
    printf 'skip\n' > "${REPO_FIXTURE}/tmp/new_ignored.txt"

    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths"
    [ "$status" -eq 0 ]
    [ "$output" = $'docs/readme.md\ndocs/staged.md\ndocs/untracked.md' ]

    rm "${REPO_FIXTURE}/docs/readme.md"
    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths"
    [[ $output != *"docs/readme.md"* ]]
}

@test "repo_emit_changed_paths emits nothing outside a git work tree" {
    mkdir -p "${BATS_TEST_TMPDIR}/plain"
    printf 'x\n' > "${BATS_TEST_TMPDIR}/plain/a.sh"
    run bash -c "cd '${BATS_TEST_TMPDIR}/plain' && GIT_CEILING_DIRECTORIES='${BATS_TEST_TMPDIR}' && export GIT_CEILING_DIRECTORIES && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "repo_emit_changed_paths lists staged files in a repository without commits" {
    local fresh="${BATS_TEST_TMPDIR}/fresh"
    bats_git_fresh_repo "${fresh}"
    printf 'x\n' > "${fresh}/staged.sh"
    printf 'y\n' > "${fresh}/loose.sh"
    git -C "${fresh}" add staged.sh
    run bash -c "cd '${fresh}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths"
    [ "$status" -eq 0 ]
    [ "$output" = $'loose.sh\nstaged.sh' ]
}

@test "repo_emit_changed_paths re-bases absolute scopes onto the current directory" {
    mkdir -p "${REPO_FIXTURE}/a" "${REPO_FIXTURE}/b"
    printf 'x\n' > "${REPO_FIXTURE}/a/one.sh"
    printf 'x\n' > "${REPO_FIXTURE}/b/two.sh"

    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths '\\.sh\$' '${REPO_FIXTURE}/a'"
    [ "$status" -eq 0 ]
    [ "$output" = "a/one.sh" ]

    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths '\\.sh\$' '${REPO_FIXTURE}'"
    [ "$output" = $'a/one.sh\nb/two.sh' ]

    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_emit_changed_paths '\\.sh\$' /elsewhere"
    [ -z "$output" ]
}

@test "repo_emit_changed_paths reports both sides of a rename and resolves .. in scopes" {
    mkdir -p "${REPO_FIXTURE}/a" "${REPO_FIXTURE}/b"
    printf 'x\n' > "${REPO_FIXTURE}/a/u.sh"
    git -C "${REPO_FIXTURE}" add a/u.sh
    git -C "${REPO_FIXTURE}" commit -q -m add
    git -C "${REPO_FIXTURE}" mv a/u.sh b/u.sh
    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && REPO_PATHS_INCLUDE_DELETED=true repo_emit_changed_paths '\\.sh\$'"
    [ "$output" = $'a/u.sh\nb/u.sh' ]
    run bash -c "cd '${REPO_FIXTURE}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && REPO_PATHS_INCLUDE_DELETED=true repo_emit_changed_paths '\\.sh\$' a/../b"
    [ "$output" = "b/u.sh" ]
}

@test "repo_emit_tracked_paths emits non-ASCII tracked paths unquoted" {
    local emitted

    printf 'doc\n' > "${REPO_FIXTURE}/docs/日本語.md"
    git -C "${REPO_FIXTURE}" add docs/日本語.md
    emitted="$(
        cd "${REPO_FIXTURE}" || exit 1
        repo_emit_tracked_paths '日本語\.md$'
    )"

    [[ ${emitted} == "docs/日本語.md" ]]
}

@test "repo_emit_tracked_paths filters tracked files" {
    local emitted

    emitted="$(
        cd "${REPO_FIXTURE}" || exit 1
        repo_emit_tracked_paths '\.md$'
    )"

    [[ ${emitted} == "docs/readme.md" ]]
    [[ ${emitted} != *".agents"* ]]
}

@test "repo_filter_paths drops excluded stdin paths" {
    local filtered

    filtered="$(printf '%s\n' \
        'docs/readme.md' \
        '.agents/skills/SKILL.md' \
        'tmp/ignored.txt' \
        | (
            cd "${REPO_FIXTURE}" || exit 1
            repo_filter_paths
        ) )"

    [[ ${filtered} == *"docs/readme.md"* ]]
    [[ ${filtered} != *".agents/skills/SKILL.md"* ]]
}

@test "repo_filter_paths excludes env paths after find enumeration" {
    local -a find_args=(.)
    local filtered raw

    mkdir -p "${REPO_FIXTURE}/.env/common"
    printf 'secret\n' > "${REPO_FIXTURE}/.env/common/secret.md"
    repo_append_find_prune_args find_args
    find_args+=(-name '*.md' -type f -print)
    raw="$(
        cd "${REPO_FIXTURE}" || exit 1
        find "${find_args[@]}" 2> /dev/null | sed 's|^\./||' | sort
    )"
    filtered="$(
        cd "${REPO_FIXTURE}" || exit 1
        find "${find_args[@]}" 2> /dev/null | sed 's|^\./||' | repo_filter_paths | sort
    )"

    [[ ${raw} == *".env/common/secret.md"* ]]
    [[ ${filtered} != *".env/common/secret.md"* ]]
    [[ ${filtered} == *"docs/readme.md"* ]]
}

@test "repo_filter_paths preserves github paths from git diff shaped input" {
    local filtered expected

    expected=$'.github/actions/loop-detect/action.yml\n.github/workflows/ci.yaml\ndocs/readme.md'
    filtered="$(printf '%s\n' \
        '.github/workflows/ci.yaml' \
        '.github/actions/loop-detect/action.yml' \
        '.agents/skills/docs-updater/SKILL.md' \
        'docs/readme.md' \
        '.env/common/local.env' \
        | (
            cd "${REPO_FIXTURE}" || exit 1
            repo_filter_paths
        ) | sort)"

    [ "${filtered}" = "$(printf '%s' "${expected}" | sort)" ]
}

@test "repo_filter_paths_by_scope keeps only paths inside the scope and keeps all for an empty scope" {
    run bash -c "source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/repo_paths.sh' && printf 'a/x\nb/y\nc/z.md\n' | repo_filter_paths_by_scope 'a,**/*.md'"
    [ "$status" -eq 0 ]
    [ "$output" = $'a/x\nc/z.md' ]
    run bash -c "source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/repo_paths.sh' && printf 'a/x\nb/y\n' | repo_filter_paths_by_scope ''"
    [ "$output" = $'a/x\nb/y' ]
    run bash -c "source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/repo_paths.sh' && printf 'a/x\nb/y\n' | repo_filter_paths_by_scope 'nope'"
    [ -z "$output" ]
}

@test "repo_nearest_ancestor_with finds the nearest directory holding the marker or fails" {
    local root="${BATS_TEST_TMPDIR}/anc"
    mkdir -p "${root}/a/b/c" "${root}/x[1]"
    touch "${root}/go.mod" "${root}/a/go.mod" "${root}/x[1]/m.tf"
    run bash -c "cd '${root}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_nearest_ancestor_with a/b/c go.mod"
    [ "$status" -eq 0 ]
    [ "$output" = "a" ]
    run bash -c "cd '${root}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_nearest_ancestor_with 'x[1]' '*.tf'"
    [ "$output" = "x[1]" ]
    run bash -c "cd '${root}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_nearest_ancestor_with a/b/c '*.tf'"
    [ "$status" -eq 1 ]
    run bash -c "cd '${root}' && source '${BATS_TEST_DIRNAME}/../../../../scripts/lib/all.sh' && repo_nearest_ancestor_with a/b/c go.mod && repo_nearest_ancestor_with . go.mod"
    [ "$output" = $'a\n.' ]
}

@test "repo_path_in_scope matches plain paths with their descendants and rejects look-alike prefixes" {
    repo_path_in_scope "src" "src/a.go"
    repo_path_in_scope "src" "src"
    repo_path_in_scope "./src/" "src/a/b.go"
    repo_path_in_scope "a, b" "b/c"
    repo_path_in_scope "." "any/path"
    run repo_path_in_scope "src" "srcx/a.go"
    [ "$status" -eq 1 ]
    run repo_path_in_scope "src/a.go" "src/b.go"
    [ "$status" -eq 1 ]
}

@test "repo_path_in_scope matches globs where * crosses slashes and /**/ also matches zero directories" {
    repo_path_in_scope "*.md" "docs/a.md"
    repo_path_in_scope "src/*.go" "src/a/b.go"
    repo_path_in_scope "docs/**/*.md" "docs/a.md"
    repo_path_in_scope "docs/**/*.md" "docs/x/y/a.md"
    repo_path_in_scope "**/a.md" "a.md"
    repo_path_in_scope "**/a.md" "x/a.md"
    run repo_path_in_scope "docs/*.md" "src/a.md"
    [ "$status" -eq 1 ]
    run repo_path_in_scope "docs/**/*.md" "docs/a.txt"
    [ "$status" -eq 1 ]
}

@test "repo_path_in_scope treats an empty scope as everything and treats a scope of only blank entries the same way" {
    repo_path_in_scope "" "any/path"
    run repo_path_in_scope " , ," "any/path"
    [ "$status" -eq 0 ]
    run repo_path_in_scope " , ,docs" "src/a.md"
    [ "$status" -eq 1 ]
}

@test "repo_path_in_scope matches zero directories for a /**/ glob with a directory prefix" {
    run repo_path_in_scope "src/a/**/b.md" "src/a/b.md"
    [ "$status" -eq 0 ]
    run repo_path_in_scope "src/a/**/b.md" "src/a/x/y/b.md"
    [ "$status" -eq 0 ]
    run repo_path_in_scope "src/a/**/b.md" "src/b.md"
    [ "$status" -eq 1 ]
    run repo_path_in_scope "a/**/b/**/c.md" "a/b/c.md"
    [ "$status" -eq 0 ]
}

@test "repo_path_is_gitignored caches repeated lookups" {
    (
        cd "${REPO_FIXTURE}" || exit 1
        repo_path_should_skip "tmp/ignored.txt" || exit 1
        [[ ${REPO_PATHS_GITIGNORE_CACHE["tmp/ignored.txt"]+set} == set ]]

        repo_path_should_skip "tmp/ignored.txt" || exit 1
        [[ ${REPO_PATHS_GITIGNORE_CACHE["tmp/ignored.txt"]} -eq 1 ]]
    )
}

@test "repo_path_is_gitignored does not change the caller's nounset option" {
    (
        cd "${REPO_FIXTURE}" || exit 1
        set +u
        repo_path_is_gitignored "tmp/ignored.txt" || true
        [[ $- != *u* ]]
    )
}

@test "repo_path_is_gitignored keeps distinct cache entries for paths that differ only by separator" {
    (
        cd "${REPO_FIXTURE}" || exit 1
        repo_path_should_skip "tmp/ignored.txt" || exit 1
        ! repo_path_is_gitignored "tmp_ignored.txt"
    )
}

@test "repo_path_is_gitignored keeps earlier cache entries across calls" {
    (
        cd "${REPO_FIXTURE}" || exit 1
        repo_path_should_skip "tmp/ignored.txt" || exit 1
        repo_path_is_gitignored "tmp/other.txt" || true
        [[ ${REPO_PATHS_GITIGNORE_CACHE["tmp/ignored.txt"]+set} == set ]]
    )
}

@test "repo_path_is_gitignored returns 1 for an empty path" {
    run repo_path_is_gitignored ""
    [ "$status" -eq 1 ]
}

@test "repo_path_should_skip allows apm package source paths" {
    run repo_path_should_skip ".apm/packages/common/foo.md"
    [ "$status" -eq 1 ]

    run repo_path_should_skip ".apm/CLAUDE.md"
    [ "$status" -eq 1 ]
}

@test "repo_path_should_skip allows github workflows and root config dotfiles" {
    run repo_path_should_skip ".github/workflows/ci.yaml"
    [ "$status" -eq 1 ]

    run repo_path_should_skip ".gitignore"
    [ "$status" -eq 1 ]

    run repo_path_should_skip ".pre-commit-config.yaml"
    [ "$status" -eq 1 ]
}

@test "repo_path_should_skip excludes agent and generated directories" {
    run repo_path_should_skip ".agents/skills/SKILL.md"
    [ "$status" -eq 0 ]

    run repo_path_should_skip ".codex/skills/foo/SKILL.md"
    [ "$status" -eq 0 ]

    run repo_path_should_skip "cursor/skills/foo/SKILL.md"
    [ "$status" -eq 0 ]

    run repo_path_should_skip "kiro/skills/foo/SKILL.md"
    [ "$status" -eq 0 ]

    run repo_path_should_skip "apm_modules/pkg/index.js"
    [ "$status" -eq 0 ]

    run repo_path_should_skip "docs/readme.md"
    [ "$status" -eq 1 ]
}

@test "repo_path_should_skip respects gitignore in a git repository" {
    (
        cd "${REPO_FIXTURE}" || exit 1
        run repo_path_should_skip "tmp/ignored.txt"
        [ "$status" -eq 0 ]

        run repo_path_should_skip "docs/readme.md"
        [ "$status" -eq 1 ]
    )
}

@test "repo_path_should_skip returns expected status for dot directory exclusion paths" {
    local path expect_scan status_code case_entry

    # path:expect_scan — 1 = scannable (repo_path_should_skip returns 1), 0 = excluded (returns 0)
    local -a cases=(
        '.github/workflows/ci.yaml:1'
        '.github/actions/foo/action.yml:1'
        '.gitignore:1'
        '.pre-commit-config.yaml:1'
        '.golangci.yaml:1'
        '.markdownlint-cli2.yaml:1'
        '.apm/packages/common/foo.md:1'
        '.agents/skills/SKILL.md:0'
        '.cursor/rules/foo.mdc:0'
        '.env/common/local.env:0'
    )

    for case_entry in "${cases[@]}"; do
        path="${case_entry%%:*}"
        expect_scan="${case_entry##*:}"
        run repo_path_should_skip "${path}"
        status_code="${status}"
        if [[ ${expect_scan} -eq 1 ]]; then
            [ "${status_code}" -eq 1 ]
        else
            [ "${status_code}" -eq 0 ]
        fi
    done
}

@test "repo_path_should_skip_base honors extra prune roots" {
    run repo_path_should_skip_base "docs/report/2026-07-20.md" docs/report
    [ "$status" -eq 0 ]

    run repo_path_should_skip_base "docs/guide/overview.md" docs/report
    [ "$status" -eq 1 ]
}
