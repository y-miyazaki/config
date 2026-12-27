#!/usr/bin/env bats
# shellcheck disable=SC2154

# Tests for .apm/packages/common/.apm/skills/markdown-validation/scripts/validate.sh
#
# Use cases:
# - several paths (files and directories) are validated in one run, duplicates collapse
# - --fix passes --fix to markdownlint-cli2 and re-runs a plain lint for the status; the default run stays read-only
# - --changed-only validates only Markdown files with uncommitted git changes, narrowed by paths, non-ASCII names included
# - --quiet hides PASS lines but keeps the VALIDATION_RESULT block and failures
# - the result block reports PASS, FAIL and SKIP per check with one-line details
# - --verbose shows markdownlint-cli2 output
# - unknown options, missing paths and non-.md files are errors
# - the validators are mocked so the result does not depend on installed tools
# - --quiet combined with --verbose is rejected

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    VALIDATE="$(bats_workspace_root)/.apm/packages/common/.apm/skills/markdown-validation/scripts/validate.sh"
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    WORK="${BATS_TEST_TMPDIR}/work"
    mkdir -p "${MOCK_BIN}" "${WORK}/docs"
    cat > "${MOCK_BIN}/markdownlint-cli2" << 'SHIM'
#!/bin/bash
echo "lint args=[$*]" >> "${MOCK_LOG}"
echo "lint-output"
[[ ${MOCK_LINT_FAIL:-} != true ]]
SHIM
    cat > "${MOCK_BIN}/markdown-link-check" << 'SHIM'
#!/bin/bash
echo "link args=[$*]" >> "${MOCK_LOG}"
SHIM
    chmod +x "${MOCK_BIN}/markdownlint-cli2" "${MOCK_BIN}/markdown-link-check"
    export MOCK_LOG="${BATS_TEST_TMPDIR}/mock.log"
    : > "${MOCK_LOG}"
    export PATH="${MOCK_BIN}:${PATH}"
    : > "${WORK}/a.md"
    : > "${WORK}/docs/b.md"
    : > "${WORK}/docs/c.md"
}

# make_repo: Commit the fixture files, then leave docs/b.md modified and d.md untracked
make_repo() {
    git -C "${WORK}" init -q
    git -C "${WORK}" add -A
    git -C "${WORK}" -c user.name=t -c user.email=t@example.com commit -q -m init
    echo change >> "${WORK}/docs/b.md"
    : > "${WORK}/d.md"
}

@test "--changed-only fails outside a git work tree" {
    run bash -c "cd '${WORK}' && GIT_CEILING_DIRECTORIES='${BATS_TEST_TMPDIR}' bash '${VALIDATE}' --changed-only"
    [ "$status" -ne 0 ]
    [[ $output == *"requires a git work tree"* ]]
}

@test "--changed-only is narrowed by positional paths" {
    make_repo
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' --changed-only docs"
    [ "$status" -eq 0 ]
    grep -q "docs/b.md" "${MOCK_LOG}"
    run grep -q "d.md" "${MOCK_LOG}"
    [ "$status" -ne 0 ]
}

@test "--changed-only validates Markdown files with a non-ASCII name" {
    make_repo
    git -C "${WORK}" config core.quotePath true
    printf '# x\n' > "${WORK}/日本.md"
    printf '# y\n' > "${WORK}/変更.md"
    git -C "${WORK}" add 変更.md
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' --changed-only"
    [ "$status" -eq 0 ]
    grep -q "日本.md" "${MOCK_LOG}"
    grep -q "変更.md" "${MOCK_LOG}"
}

@test "--changed-only validates modified and untracked Markdown files only" {
    make_repo
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' --changed-only"
    [ "$status" -eq 0 ]
    grep -q "docs/b.md" "${MOCK_LOG}"
    grep -q "work/d.md" "${MOCK_LOG}"
    run grep -q "docs/c.md" "${MOCK_LOG}"
    [ "$status" -ne 0 ]
}

@test "--changed-only with no changes skips both checks" {
    git -C "${WORK}" init -q
    git -C "${WORK}" add -A
    git -C "${WORK}" -c user.name=t -c user.email=t@example.com commit -q -m init
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' --changed-only"
    [ "$status" -eq 0 ]
    [[ $output == *"no .md files found"* ]]
}

@test "--fix passes --fix to markdownlint-cli2 and the default does not" {
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' a.md"
    [ "$status" -eq 0 ]
    run grep -q -- "--fix" "${MOCK_LOG}"
    [ "$status" -ne 0 ]
    : > "${MOCK_LOG}"
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' --fix a.md"
    [ "$status" -eq 0 ]
    grep -q -- "lint args=\[--no-globs --fix " "${MOCK_LOG}"
    # The status comes from a plain re-run after the fix
    [ "$(grep -c -- "lint args=" "${MOCK_LOG}")" -eq 2 ]
    grep -q -- "lint args=\[--no-globs [^-]" "${MOCK_LOG}"
}

@test "--quiet keeps output on failure" {
    run bash -c "cd '${WORK}' && MOCK_LINT_FAIL=true bash '${VALIDATE}' --quiet a.md"
    [ "$status" -eq 1 ]
    [[ $output == *"fail markdownlint-cli2"* ]]
    [[ $output == *"VALIDATION_RESULT tool=markdown status=FAIL"* ]]
}

@test "--quiet suppresses PASS lines and keeps the result block" {
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' --quiet a.md"
    [ "$status" -eq 0 ]
    [[ $output == "VALIDATION_RESULT tool=markdown status=PASS"* ]]
    [[ $output != *"✓"* ]]
}

@test "--verbose shows markdownlint-cli2 output and the default hides it" {
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' a.md"
    [[ $output != *"lint-output"* ]]
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' --verbose a.md"
    [[ $output == *"lint-output"* ]]
}

@test "a missing path is an error" {
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' a.md nope.md"
    [ "$status" -ne 0 ]
    [[ $output == *"Path not found: nope.md"* ]]
}

@test "a non-Markdown file is an error" {
    : > "${WORK}/x.txt"
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' x.txt"
    [ "$status" -ne 0 ]
    [[ $output == *"must have .md extension"* ]]
}

@test "several paths are validated once each in one run" {
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' a.md docs docs/b.md"
    [ "$status" -eq 0 ]
    [ "$(grep -c '^link ' "${MOCK_LOG}")" -eq 3 ]
    [ "$(grep -c '^lint ' "${MOCK_LOG}")" -eq 1 ]
}

@test "unknown options are rejected and --help lists the shared flags" {
    run bash "${VALIDATE}" --no-such-option
    [ "$status" -ne 0 ]
    run bash "${VALIDATE}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"--fix"* && $output == *"--changed-only"* && $output == *"--quiet"* && $output == *"--verbose"* ]]
}

@test "--quiet combined with --verbose is rejected" {
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' -q -v a.md"
    [ "$status" -ne 0 ]
    [[ $output == *"--quiet and --verbose cannot be combined"* ]]
}

@test "the result block lists each check and keeps a failing detail on one line" {
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' a.md"
    [ "$status" -eq 0 ]
    [[ $output == *'CHECK name=markdownlint_cli2 status=PASS detail="1 files"'* ]]
    [[ $output == *'CHECK name=markdown_link_check status=PASS'* ]]
    printf '#!/bin/bash\nprintf "bad \\"q\\" | x\\nnext\\n"\nexit 1\n' > "${MOCK_BIN}/markdown-link-check"
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' a.md"
    [ "$status" -eq 1 ]
    [[ $output == *"CHECK name=markdown_link_check status=FAIL detail=\""*"bad 'q' / x next\""* ]]
}

@test "the result block reports SKIP when no Markdown file is found" {
    mkdir -p "${WORK}/none"
    run bash -c "cd '${WORK}' && bash '${VALIDATE}' none"
    [ "$status" -eq 0 ]
    [[ $output == *'CHECK name=markdownlint_cli2 status=SKIP detail="no Markdown files found"'* ]]
}
