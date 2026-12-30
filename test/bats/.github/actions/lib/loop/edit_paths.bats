#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/lib/loop/edit_paths.sh

# Use cases:
# - edit_paths_collect_allowlist_violations returns nothing when allowlist unset
# - edit_paths_collect_allowlist_violations / edit_paths_collect_denylist_violations ignore the legacy
#   ALLOWLIST / DENYLIST names (only AGENT_EDIT_ALLOWLIST / AGENT_EDIT_DENYLIST count)
# - edit_paths_collect_allowlist_violations flags paths outside allowlist
# - edit_paths_collect_allowlist_violations matches docs root markdown via ** glob
# - edit_paths_collect_allowlist_violations matches nested docs markdown via ** glob
# - edit_paths_path_matches_glob supports trailing ** directory patterns
# - edit_paths_path_matches_glob trims blanks and keeps a pattern holding a quote or backslash
# - edit_paths_collect_denylist_violations still flags a path whose denylist glob holds a quote
# - edit_paths_path_matches_glob matches a root-level file against a leading ** pattern
# - edit_paths_path_matches_glob treats a bare ** as matching every path
# - edit_paths_collect_denylist_violations flags denylisted paths
# - edit_paths_collect_denylist_violations matches ** at start of pattern
# - edit_paths_collect_denylist_violations returns nothing when denylist unset
# - the denylist ignores letter case and the allowlist does not
# - edit_paths_list_diff_paths lists non-ASCII paths unquoted and both sides of a rename
# - edit_paths_list_diff_paths fails with 2 on a path with a control char, quote, or backslash
# - edit_paths_list_diff_paths fails with 2 on a path that is not valid UTF-8
# - edit_paths_list_diff_paths fails with 1 when git diff fails

# - edit_paths_apply_platform_denylist_default merges the platform default with the caller denylist
# - platform default denylist blocks secrets, private keys and executable agent config
# - platform default denylist leaves ordinary files and instruction content editable
# - the platform denylist blocks replacing .kiro or .vscode itself but not other files below .vscode

bats_require_minimum_version 1.5.0

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/edit_paths.sh"
}

@test "edit_paths_path_matches_glob trims blanks and keeps a pattern holding a quote or backslash" {
    run edit_paths_path_matches_glob "docs/it's.md" "  docs/it's.md  "
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob "docs/it's.md" "**/it's*"
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob 'a\b.txt' 'a\b.txt'
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob "docs/x.md" "   "
    [ "$status" -eq 1 ]
}

@test "edit_paths_collect_denylist_violations still flags a path whose denylist glob holds a quote" {
    AGENT_EDIT_DENYLIST="**/it's*"
    run edit_paths_collect_denylist_violations "docs/it's.md"
    [[ $output == *"docs/it's.md"* ]]
}

@test "edit_paths_collect_allowlist_violations returns nothing when allowlist unset" {
    unset AGENT_EDIT_ALLOWLIST
    run edit_paths_collect_allowlist_violations $'docs/a.md\nsrc/b.go'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "edit_paths_collect_allowlist_violations ignores the legacy ALLOWLIST name" {
    unset AGENT_EDIT_ALLOWLIST
    ALLOWLIST="docs/*"
    run edit_paths_collect_allowlist_violations $'docs/a.md\nsrc/b.go'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "edit_paths_collect_allowlist_violations flags paths outside allowlist" {
    AGENT_EDIT_ALLOWLIST="docs/*,README.md"
    output=$(edit_paths_collect_allowlist_violations $'docs/a.md\nsrc/b.go')
    [[ ${output} == *"src/b.go"* ]]
    [[ ${output} != *"docs/a.md"* ]]
}

@test "edit_paths_collect_allowlist_violations matches docs root markdown via ** glob" {
    AGENT_EDIT_ALLOWLIST="docs/**/*.md,README.md,mkdocs.yml"
    output=$(edit_paths_collect_allowlist_violations $'docs/index.md\nsrc/b.go')
    [[ ${output} != *"docs/index.md"* ]]
    [[ ${output} == *"src/b.go"* ]]
}

@test "edit_paths_collect_allowlist_violations matches nested docs markdown via ** glob" {
    AGENT_EDIT_ALLOWLIST="docs/**/*.md"
    output=$(edit_paths_collect_allowlist_violations $'docs/explanation/architecture.md\nREADME.md')
    [[ ${output} != *"docs/explanation/architecture.md"* ]]
    [[ ${output} == *"README.md"* ]]
}

@test "edit_paths_path_matches_glob supports trailing ** directory patterns" {
    run edit_paths_path_matches_glob ".github/workflows/ci.yaml" ".github/**"
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob "README.md" ".github/**"
    [ "$status" -eq 1 ]
}

@test "edit_paths_path_matches_glob matches a root-level file against a leading ** pattern" {
    run edit_paths_path_matches_glob ".env" "**/.env"
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob "credentials.json" "**/credentials*"
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob "notes.txt" "**/.env"
    [ "$status" -eq 1 ]
}

@test "edit_paths_path_matches_glob treats a bare ** as matching every path" {
    run edit_paths_path_matches_glob "a/b/c.txt" "**"
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob ".env" "**"
    [ "$status" -eq 0 ]
}

@test "edit_paths_collect_denylist_violations flags denylisted paths" {
    AGENT_EDIT_DENYLIST="**/.env,**/secrets*"
    output=$(edit_paths_collect_denylist_violations $'docs/a.md\nnested/.env\nconfig/secrets.json')
    [[ ${output} == *"nested/.env"* ]]
    [[ ${output} == *"config/secrets.json"* ]]
    [[ ${output} != *"docs/a.md"* ]]
}

@test "edit_paths_collect_denylist_violations matches ** at start of pattern" {
    AGENT_EDIT_DENYLIST="**/.env"
    output=$(edit_paths_collect_denylist_violations $'nested/.env\n.env')
    [[ ${output} == *"nested/.env"* ]]
    # Root-level ".env" must appear as its own violation line, not merely as a
    # substring of "nested/.env" (regression guard for the leading ** glob).
    while IFS= read -r line; do
        [[ ${line} == ".env" ]] && found_root_env="true"
    done <<< "${output}"
    [[ ${found_root_env:-} == "true" ]]
}

@test "the denylist ignores letter case and the allowlist does not" {
    AGENT_EDIT_DENYLIST="Src/Secret/**,exact/File.txt"
    AGENT_EDIT_ALLOWLIST="docs/**"
    output=$(edit_paths_collect_denylist_violations $'src/SECRET/a.txt\nEXACT/file.TXT\nsrc/other.txt')
    [[ ${output} == $'src/SECRET/a.txt\nEXACT/file.TXT' ]]
    output=$(edit_paths_collect_allowlist_violations $'docs/a.md\nDocs/a.md')
    [[ ${output} == "Docs/a.md" ]]
}

@test "edit_paths_apply_platform_denylist_default fills empty AGENT_EDIT_DENYLIST" {
    unset AGENT_EDIT_DENYLIST
    edit_paths_apply_platform_denylist_default
    [[ ${AGENT_EDIT_DENYLIST} == "${DEFAULT_EXECUTE_DENYLIST}" ]]
    # Domain paths belong in the repository's own caller denylist.
    [[ ${AGENT_EDIT_DENYLIST} != *"migration"* ]]
    [[ ${AGENT_EDIT_DENYLIST} != *"infrastructure"* ]]
}

@test "edit_paths_apply_platform_denylist_default merges the platform default with the caller denylist" {
    AGENT_EDIT_DENYLIST="custom/**"
    edit_paths_apply_platform_denylist_default
    [[ ${AGENT_EDIT_DENYLIST} == "${DEFAULT_EXECUTE_DENYLIST},custom/**" ]]
    run edit_paths_collect_denylist_violations $'custom/a.txt\n.mcp.json\nsrc/ok.txt'
    [[ ${output} == *"custom/a.txt"* && ${output} == *".mcp.json"* && ${output} != *"src/ok.txt"* ]]
}

@test "platform default denylist blocks secrets, private keys and executable agent config" {
    local path
    edit_paths_apply_platform_denylist_default
    for path in .env .env.local app/.env.production credentials credentials.json credentials/aws.json \
        config/secrets/prod.yaml secrets.yaml docs/secrets-policy.md id_rsa home/id_rsa.pub id_ed25519 \
        certs/server.pem tls/private.key store.p12 store.pfx \
        .claude/settings.json .claude/settings.local.json .mcp.json pkg/.mcp.json .github/mcp.json \
        .github/hooks/pre.json .claude/hooks/a/scripts/x.sh .cursor/hooks/x.sh .github/copilot/settings.json .cursor/hooks.json .cursor/cli.json \
        .cursor/mcp.json .codex/config.toml .codex/hooks.json .claude .cursor .github .github/copilot \
        .husky .kiro/hooks .kiro/settings .husky/pre-commit .kiro/hooks/a.json .kiro/settings/mcp.json .pre-commit-config.yaml \
        pkg/.pre-commit-config-go.yaml .vscode/settings.json .vscode/tasks.json \
        .devcontainer .devcontainer.json .devcontainer/devcontainer.json .devcontainer/go/Dockerfile env/example/.devcontainer/cursor/devcontainer.json \
        .Claude/settings.json .VSCode/tasks.json .MCP.json certs/SERVER.PEM; do
        run edit_paths_collect_denylist_violations "${path}"
        [[ ${output} == *"${path}"* ]] || {
            echo "not blocked: ${path}"; return 1
        }
    done
}

@test "platform default denylist leaves ordinary files and instruction content editable" {
    local path
    edit_paths_apply_platform_denylist_default
    for path in README.md src/main.go docs/environment.md CLAUDE.md AGENTS.md .claude/skills/x/SKILL.md \
        .claude/rules/a.md .github/workflows/ci.yaml .claude/hooks-notes.md .github/mcp-notes.md .cursor/rules/a.mdc keys.txt monkey.txt \
        .kiro/steering/a.md .vscode/extensions.json .pre-commit-config-notes.md docs/devcontainer.md; do
        run edit_paths_collect_denylist_violations "${path}"
        [[ -z ${output} ]] || {
            echo "blocked: ${path}"; return 1
        }
    done
}

@test "edit_paths_collect_denylist_violations ignores the legacy DENYLIST name" {
    unset AGENT_EDIT_DENYLIST
    DENYLIST="**/.env"
    run edit_paths_collect_denylist_violations $'docs/a.md\n.env'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "edit_paths_collect_denylist_violations returns nothing when denylist unset" {
    unset AGENT_EDIT_DENYLIST
    run edit_paths_collect_denylist_violations $'docs/a.md\n.env'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

# make_diff_repo: repo on main with secrets.txt, branch feature checked out.
function make_diff_repo {
    REPO="${BATS_TEST_TMPDIR}/repo"
    git init -q -b main "${REPO}"
    git -C "${REPO}" config user.email t@example.com
    git -C "${REPO}" config user.name t
    printf 'x\n' > "${REPO}/secrets.txt"
    git -C "${REPO}" add secrets.txt
    git -C "${REPO}" commit -q -m base
    git -C "${REPO}" checkout -q -b feature
}

@test "edit_paths_list_diff_paths fails with 1 when git diff fails" {
    make_diff_repo
    run bash -c 'cd "$1" && source "$2" && edit_paths_list_diff_paths missing-ref...HEAD --' _ "${REPO}" \
        "$(bats_workspace_root)/.github/actions/lib/loop/edit_paths.sh"
    [ "$status" -eq 1 ]
}

@test "edit_paths_list_diff_paths fails with 2 on unsafe path characters" {
    local name
    make_diff_repo
    for name in $'a\nb.txt' $'a\tb.txt' 'a"b.txt' 'a\b.txt'; do
        git -C "${REPO}" checkout -q -B feature main
        printf 'x\n' > "${REPO}/${name}"
        git -C "${REPO}" add -- "${name}"
        git -C "${REPO}" commit -q -m unsafe
        # shellcheck disable=SC2016
        run --separate-stderr bash -c 'cd "$1" && source "$2" && edit_paths_list_diff_paths main...HEAD --' _ "${REPO}" \
            "$(bats_workspace_root)/.github/actions/lib/loop/edit_paths.sh"
        [ "$status" -eq 2 ]
        [ -z "$output" ]
        [[ $stderr == *"unsafe characters in changed path"* ]]
    done
}

@test "edit_paths_list_diff_paths fails with 2 on a path that is not valid UTF-8" {
    local name
    make_diff_repo
    for name in $'d\xff/.env' $'secrets\xff.txt' $'.github/workflows/\xff.yml'; do
        git -C "${REPO}" checkout -q -B feature main
        mkdir -p "$(dirname "${REPO}/${name}")"
        printf 'x\n' > "${REPO}/${name}"
        git -C "${REPO}" add -- "${name}"
        git -C "${REPO}" commit -q -m invalid
        # shellcheck disable=SC2016
        run --separate-stderr bash -c 'cd "$1" && source "$2" && edit_paths_list_diff_paths main...HEAD --' _ "${REPO}" \
            "$(bats_workspace_root)/.github/actions/lib/loop/edit_paths.sh"
        [ "$status" -eq 2 ]
        [ -z "$output" ]
        [[ $stderr == *"not valid UTF-8"* ]]
    done
}

@test "edit_paths_list_diff_paths lists non-ASCII paths unquoted and both sides of a rename" {
    make_diff_repo
    mkdir -p "${REPO}/.github/workflows" "${REPO}/dé"
    printf 'on: push\n' > "${REPO}/.github/workflows/é.yaml"
    git -C "${REPO}" mv secrets.txt dé/notes.txt
    git -C "${REPO}" add .github
    git -C "${REPO}" commit -q -m change
    run bash -c 'cd "$1" && source "$2" && edit_paths_list_diff_paths main...HEAD --' _ "${REPO}" \
        "$(bats_workspace_root)/.github/actions/lib/loop/edit_paths.sh"
    [ "$status" -eq 0 ]
    [ "$output" = $'.github/workflows/é.yaml\ndé/notes.txt\nsecrets.txt' ]
}

@test "edit_paths_path_matches_glob treats a brace as a literal character" {
    run edit_paths_path_matches_glob "a/{x}.tf" "a/{x}*"
    [ "$status" -eq 0 ]
    run edit_paths_path_matches_glob "a/x.tf" "a/{x}*"
    [ "$status" -eq 1 ]
}

@test "platform default denylist blocks replacing an agent config directory itself" {
    edit_paths_apply_platform_denylist_default
    run edit_paths_collect_denylist_violations $'.kiro\napp/.vscode\n.kiro/hooks\n.kiro/settings\n.husky\n.vscode/launch.json'
    [[ ${output} == *".kiro"* && ${output} == *"app/.vscode"* && ${output} == *".husky"* ]]
    [[ ${output} == *".kiro/hooks"* && ${output} == *".kiro/settings"* ]]
    [[ ${output} != *"launch.json"* ]]
}
