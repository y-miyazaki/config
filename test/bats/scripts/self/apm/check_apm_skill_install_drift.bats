#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/apm/check_apm_skill_install_drift.sh
#
# Use cases:
# - reports OK when every loop skill mirror matches its APM source
# - reports a differing file in an install mirror and exits 1
# - reports a missing install mirror directory per target
# - reports a missing APM source for a skill
# - reports files present only in a mirror
# - ignores __pycache__ directories when comparing
# - sourcing the script defines functions without running main
# - record_drift appends lines and increments DRIFT_COUNT

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

LOOP_SKILLS_FIXTURE=(
    changelog
    ci-sweeper
    docs-updater
    github-issue-autofix
    github-issue-triage
    github-pr-review
    github-pr-revise
    refactor
    tech-debt
    test-gap
)

setup() {
    REPO_ROOT="$(bats_workspace_root)"
    FIXTURE="${BATS_TEST_TMPDIR}/ws"
    SCRIPT="${FIXTURE}/scripts/self/apm/check_apm_skill_install_drift.sh"
    mkdir -p "${FIXTURE}/scripts/self/apm"
    cp "${REPO_ROOT}/scripts/self/apm/check_apm_skill_install_drift.sh" "${SCRIPT}"
    cp "${REPO_ROOT}/scripts/self/apm/apm_skill_root.sh" "${FIXTURE}/scripts/self/apm/apm_skill_root.sh"

    local skill target
    for skill in "${LOOP_SKILLS_FIXTURE[@]}"; do
        mkdir -p "${FIXTURE}/.apm/packages/pkg/.apm/skills/${skill}"
        printf 'name: %s\n' "${skill}" > "${FIXTURE}/.apm/packages/pkg/.apm/skills/${skill}/SKILL.md"
        for target in .claude/skills .agents/skills; do
            mkdir -p "${FIXTURE}/${target}/${skill}"
            printf 'name: %s\n' "${skill}" > "${FIXTURE}/${target}/${skill}/SKILL.md"
        done
    done
}

@test "check_apm_skill_install_drift exits 1 and names a differing mirror file" {
    printf 'changed\n' > "${FIXTURE}/.claude/skills/refactor/SKILL.md"
    run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [[ $output == *"SKILL.md"*"differ"* ]]
    [[ $output == *"apm skill install drift: 1 issue(s)"* ]]
}

@test "check_apm_skill_install_drift ignores __pycache__ directories" {
    mkdir -p "${FIXTURE}/.agents/skills/test-gap/__pycache__"
    printf 'x\n' > "${FIXTURE}/.agents/skills/test-gap/__pycache__/a.pyc"
    run bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    [[ $output == *"drift: OK"* ]]
}

@test "check_apm_skill_install_drift reports a missing APM source per target" {
    rm -rf "${FIXTURE}/.apm/packages/pkg/.apm/skills/changelog"
    run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [[ $output == *"Missing APM source for skill: changelog"* ]]
    [[ $output == *"apm skill install drift: 2 issue(s)"* ]]
}

@test "check_apm_skill_install_drift reports a missing install mirror" {
    rm -rf "${FIXTURE}/.agents/skills/test-gap"
    run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [[ $output == *"Missing install mirror: .agents/skills/test-gap"* ]]
    [[ $output == *"apm skill install drift: 1 issue(s)"* ]]
}

@test "check_apm_skill_install_drift reports files only present in a mirror" {
    printf 'stray\n' > "${FIXTURE}/.claude/skills/tech-debt/extra.md"
    run bash "${SCRIPT}"
    [ "$status" -eq 1 ]
    [[ $output == *"Only in"*"extra.md"* ]]
}

@test "check_apm_skill_install_drift reports OK when mirrors match sources" {
    run bash "${SCRIPT}"
    [ "$status" -eq 0 ]
    [[ $output == *"apm skill install drift: OK (10 skills"*"2 targets)"* ]]
}

@test "record_drift appends lines and increments DRIFT_COUNT" {
    run bash -c "source '${SCRIPT}'; record_drift one; record_drift two; echo \"\${DRIFT_COUNT}:\${DRIFT_LINES[*]}\""
    [ "$status" -eq 0 ]
    [ "$output" = "2:one two" ]
}

@test "sourcing the script does not run main" {
    run bash -c "source '${SCRIPT}'; declare -F main check_skill_target_drift record_drift | wc -l"
    [ "$status" -eq 0 ]
    [ "$output" = "3" ]
}

@test "check_apm_skill_install_drift rejects an unknown option" {
    run bash "${SCRIPT}" --bogus
    [ "$status" -eq 2 ]
}

@test "check_apm_skill_install_drift prints usage for --help" {
    run bash "${SCRIPT}" --help
    [ "$status" -eq 0 ]
    [[ $output == *"Usage:"* ]]
}
