#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

bats_require_minimum_version 1.5.0

# Tests for scripts/self/apm/sync_guidelines_from_categories.pl
#
# Use cases:
# - sync emits ItemID title lines under ## Guidelines
# - sync omits Check: children from always-on Guidelines (thin instructions)
# - sync regenerates common-checklist.md from category rule titles
# - sync appends Code Modification Guidelines when configured for the skill
# - go-review and python-review keep TEST/TAP categories out of instructions Guidelines but in the checklist
# - a level written in the category file wins over the instructions level
# - skipped skills are reported instead of a plain "sync completed"
# - a missing Guidelines block in the instructions file is reported

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

SYNC_SCRIPT="$(bats_workspace_root)/scripts/self/apm/sync_guidelines_from_categories.pl"

setup() {
    FIXTURE_ROOT="${BATS_TEST_TMPDIR}/sync-guidelines-root"
    rm -rf "${FIXTURE_ROOT}"
    REF_DIR="${FIXTURE_ROOT}/.apm/packages/common/.apm/skills/agent-skills-review/references"
    INSTR="${FIXTURE_ROOT}/.apm/packages/common/.apm/instructions/agent-skills.instructions.md"
    mkdir -p "${REF_DIR}" "$(dirname "${INSTR}")"

    cat > "${REF_DIR}/category-anti-patterns.md" << 'EOF'
# Anti-Patterns (AP)

**AP-01 (SHOULD): Fixture anti-pattern rule**

Check: Is the anti-pattern rule deferred until after domain sections?
Why: STRUCT-05 requires domain rules before Anti-Patterns.
Fix: Order category files with AP sections last in sync output.
EOF

    cat > "${REF_DIR}/category-structure.md" << 'EOF'
# Structural Checks (S)

**S-01 (MUST): SKILL.md has the five required ## sections**

Check: Does SKILL.md have all 5 required sections at ## heading level?
Why: Complete structure ensures reviewability.
Fix: Add missing ## sections.

**S-99 (SHOULD): Fixture-only secondary rule**

Check: Is the secondary rule present for checklist coverage?
Why: Ensures multiple rules sync.
Fix: Keep the rule.
EOF

    cat > "${REF_DIR}/common-checklist.md" << 'EOF'
# Agent Skills Review Checklist

## Structural Checks (S)
- S-OLD (MUST): stale entry replaced by sync
EOF

    cat > "${INSTR}" << 'EOF'
# Agent Skills Instructions

## Scope

- Scope covers skill authoring.

## Standards

Document non-obvious rules only.

## Guidelines

### Structural Checks (S)
- S-OLD (MUST): stale guideline replaced by sync

### Code Modification Guidelines

- stale code mod bullet

## Testing and Validation

On-demand validation: see agent-skills-review skill SKILL.md.
EOF
}

@test "sync_guidelines parses H1 category section headers" {
    run bash -c "cd '${FIXTURE_ROOT}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]
    grep -q 'S-01 (MUST): SKILL.md has the five required ## sections' "${REF_DIR}/common-checklist.md"
    grep -q '## Structural Checks (S)' "${REF_DIR}/common-checklist.md"
}

@test "sync_guidelines emits ItemID titles without Check children" {
    run bash -c "cd '${FIXTURE_ROOT}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ ${output} == *"sync completed"* ]]

    # Thin Guidelines: ItemID titles present, Check: absent between Guidelines and Testing
    grep -q 'S-01 (MUST): SKILL.md has the five required ## sections' "${INSTR}"
    grep -q 'S-99 (SHOULD): Fixture-only secondary rule' "${INSTR}"
    guidelines_block="$(awk '/^## Guidelines$/{p=1;next} /^## /{p=0} p' "${INSTR}")"
    [[ ${guidelines_block} != *"Check:"* ]]

    # Checklist regenerated from category titles
    grep -q 'S-01 (MUST): SKILL.md has the five required ## sections' "${REF_DIR}/common-checklist.md"
    run ! grep -q 'S-OLD' "${REF_DIR}/common-checklist.md"

    # Code Modification Guidelines retained from script defaults for agent-skills-review
    grep -q 'Automate deterministic checks' "${INSTR}"
}
@test "sync_guidelines leaves a blank line after every H3 heading like prettier" {
    run bash -c "cd '${FIXTURE_ROOT}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]

    # Count H3 headings whose next line is not blank; prettier would rewrite those.
    unspaced="$(awk '/^## Guidelines$/{p=1;next} /^## /{p=0} p{ if (h && $0 != "") n++; h = ($0 ~ /^### /) } END{print n+0}' "${INSTR}")"
    [ "${unspaced}" -eq 0 ]
    grep -q '^### Structural Checks (S)$' "${INSTR}"
}
@test "sync_guidelines leaves a blank line after every H2 heading in common-checklist.md like prettier" {
    run bash -c "cd '${FIXTURE_ROOT}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]

    unspaced="$(awk '{ if (h && $0 != "") n++; h = ($0 ~ /^## /) } END{print n+0}' "${REF_DIR}/common-checklist.md")"
    [ "${unspaced}" -eq 0 ]
    grep -q '^## Structural Checks (S)$' "${REF_DIR}/common-checklist.md"
}
@test "sync_guidelines keeps one blank line before Testing and Validation" {
    run bash -c "cd '${FIXTURE_ROOT}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]

    # Code Modification Guidelines are retained for agent-skills-review: no double blank line before the next H2.
    doubled="$(awk 'prev == "" && $0 == "" { n++ } { prev = $0 } END{print n+0}' "${INSTR}")"
    [ "${doubled}" -eq 0 ]
    grep -q '^## Testing and Validation$' "${INSTR}"
}
@test "sync_guidelines places anti-patterns after domain sections" {
    run bash -c "cd '${FIXTURE_ROOT}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]

    guidelines_block="$(awk '/^## Guidelines$/{p=1;next} /^## /{p=0} p' "${INSTR}")"
    s_line="$(printf '%s\n' "${guidelines_block}" | grep -n '### Structural Checks (S)' | cut -d: -f1)"
    ap_line="$(printf '%s\n' "${guidelines_block}" | grep -n '### Anti-Patterns (AP)' | cut -d: -f1)"
    cmg_line="$(printf '%s\n' "${guidelines_block}" | grep -n '### Code Modification Guidelines' | cut -d: -f1)"

    [ -n "${s_line}" ]
    [ -n "${ap_line}" ]
    [ -n "${cmg_line}" ]
    [ "${s_line}" -lt "${ap_line}" ]
    [ "${ap_line}" -lt "${cmg_line}" ]
}
@test "go-review excludes test categories from go.instructions Guidelines" {
    local root="${BATS_TEST_TMPDIR}/go-split-root"
    local ref="${root}/.apm/packages/go/.apm/skills/go-review/references"
    local instr="${root}/.apm/packages/go/.apm/instructions/go.instructions.md"
    rm -rf "${root}"
    mkdir -p "${ref}" "$(dirname "${instr}")"

    cat > "${ref}/category-architecture.md" << 'EOF'
# Architecture (ARCH)

**ARCH-01 (SHOULD): Fixture architecture rule**

Check: Is the architecture rule present?
Why: Domain rules belong in go.instructions Guidelines.
Fix: Keep ARCH in instructions output.
EOF

    cat > "${ref}/category-testing.md" << 'EOF'
# Testing (TEST)

**TEST-01 (SHOULD): Fixture test rule**

Check: Is the test rule excluded from go.instructions?
Why: Test rules belong in go-test.instructions only.
Fix: Exclude category-testing.md from go.instructions sync.
EOF

    cat > "${ref}/category-test-anti-patterns.md" << 'EOF'
# Test Anti-Patterns (TAP)

**TAP-01 (SHOULD): Fixture tap rule**

Check: Is TAP excluded from go.instructions?
Why: TAP belongs in go-test.instructions only.
Fix: Exclude category-test-anti-patterns.md from go.instructions sync.
EOF

    cat > "${ref}/common-checklist.md" << 'EOF'
# Go Review Checklist
EOF

    cat > "${instr}" << 'EOF'
# Go Development Instructions

## Scope

- Scope covers Go source.

## Standards

## Guidelines

### Stale

- STALE (MUST): replaced by sync

## Testing and Validation

On-demand validation: see go-validation skill SKILL.md.
EOF

    run bash -c "cd '${root}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]

    guidelines_block="$(awk '/^## Guidelines$/{p=1;next} /^## /{p=0} p' "${instr}")"
    [[ ${guidelines_block} == *"ARCH-01 (SHOULD): Fixture architecture rule"* ]]
    [[ ${guidelines_block} != *"TEST-01"* ]]
    [[ ${guidelines_block} != *"TAP-01"* ]]

    grep -q 'TEST-01 (SHOULD): Fixture test rule' "${ref}/common-checklist.md"
    grep -q 'TAP-01 (SHOULD): Fixture tap rule' "${ref}/common-checklist.md"
}
@test "python-review excludes its testing category from python.instructions Guidelines and appends its code modification default" {
    local root="${BATS_TEST_TMPDIR}/python-split-root"
    local ref="${root}/.apm/packages/python/.apm/skills/python-review/references"
    local instr="${root}/.apm/packages/python/.apm/instructions/python.instructions.md"
    mkdir -p "${ref}" "$(dirname "${instr}")"

    cat > "${ref}/category-error-handling.md" << 'EOF'
# Error Handling (ERR)

**ERR-01 (SHOULD): Fixture error rule**

Check: Is the error rule present?
Why: Domain rules belong in python.instructions Guidelines.
Fix: Keep ERR in instructions output.
EOF

    cat > "${ref}/category-testing.md" << 'EOF'
# Testing (TEST)

**TEST-01 (SHOULD): Fixture test rule**

Check: Is the test rule excluded from python.instructions?
Why: Test rules belong in pytest.instructions only.
Fix: Exclude category-testing.md from python.instructions sync.
EOF

    cat > "${ref}/common-checklist.md" << 'EOF'
# Python Review Checklist
EOF

    cat > "${instr}" << 'EOF'
# Python Development Instructions

## Scope

- Scope covers Python source.

## Standards

## Guidelines

### Stale

- STALE (MUST): replaced by sync

## Testing and Validation

On-demand validation: see python-validation skill SKILL.md.
EOF

    run bash -c "cd '${root}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]

    guidelines_block="$(awk '/^## Guidelines$/{p=1;next} /^## /{p=0} p' "${instr}")"
    [[ ${guidelines_block} == *"ERR-01 (SHOULD): Fixture error rule"* ]]
    [[ ${guidelines_block} != *"TEST-01"* ]]
    [[ ${guidelines_block} != *"STALE"* ]]
    [[ ${guidelines_block} == *"### Code Modification Guidelines"*"add or update pytest tests in the same change"* ]]

    grep -q 'TEST-01 (SHOULD): Fixture test rule' "${ref}/common-checklist.md"
}

@test "shell-script excludes TEST-00 from Guidelines while keeping review checklist" {
    local root="${BATS_TEST_TMPDIR}/shell-test00-root"
    local ref="${root}/.apm/packages/shell-script/.apm/skills/shell-script-review/references"
    local instr="${root}/.apm/packages/shell-script/.apm/instructions/shell-script.instructions.md"
    rm -rf "${root}"
    mkdir -p "${ref}" "$(dirname "${instr}")"

    cat > "${ref}/category-testing.md" << 'EOF'
# Testing (TEST)

**TEST-00 (MUST): Fixture pairing rule**

Check: Is the pairing rule excluded from shell-script Guidelines?
Why: Pairing belongs in Scope prose only.
Fix: Exclude TEST-00 from synced Guidelines.

**TEST-01 (SHOULD): Fixture ordering rule**

Check: Is TEST-01 still synced into Guidelines?
Why: Non-pairing test rules remain in Guidelines.
Fix: Keep TEST-01 in sync output.
EOF

    cat > "${ref}/common-checklist.md" << 'EOF'
# Shell Script Review Checklist
EOF

    cat > "${instr}" << 'EOF'
# Shell Script Instructions

## Scope

- When adding or materially changing a shell script or sourced library, add or update the matching Bats suite in the same change (MUST).

## Standards

## Guidelines

### Stale

- STALE (MUST): replaced by sync

## Testing and Validation

On-demand validation: see shell-script-validation skill SKILL.md.
EOF

    run bash -c "cd '${root}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]

    guidelines_block="$(awk '/^## Guidelines$/{p=1;next} /^## /{p=0} p' "${instr}")"
    [[ ${guidelines_block} != *"TEST-00"* ]]
    [[ ${guidelines_block} == *"TEST-01 (SHOULD): Fixture ordering rule"* ]]
    grep -q 'TEST-00 (MUST): Fixture pairing rule' "${ref}/common-checklist.md"
}

@test "sync_guidelines preserves MUST levels from thin Guidelines bullets" {
    local root="${BATS_TEST_TMPDIR}/thin-level-root"
    local ref="${root}/.apm/packages/common/.apm/skills/agent-skills-review/references"
    local instr="${root}/.apm/packages/common/.apm/instructions/agent-skills.instructions.md"
    rm -rf "${root}"
    mkdir -p "${ref}" "$(dirname "${instr}")"

    cat > "${ref}/category-structure.md" << 'EOF'
# Structural Checks (S)

**S-01: Fixture rule title missing inline level**
EOF

    cat > "${ref}/common-checklist.md" << 'EOF'
# Agent Skills Review Checklist
EOF

    cat > "${instr}" << 'EOF'
# Agent Skills Instructions

## Scope

- Scope covers skill authoring.

## Standards

Document non-obvious rules only.

## Guidelines

### Structural Checks (S)
- S-01 (MUST): Fixture rule with thin bullet level

## Testing and Validation

On-demand validation: see agent-skills-review skill SKILL.md.
EOF

    run bash -c "cd '${root}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]
    grep -q 'S-01 (MUST): Fixture rule title missing inline level' "${ref}/category-structure.md"
}

@test "sync_guidelines lets a level written in the category file win over the instructions level" {
    local root="${BATS_TEST_TMPDIR}/category-level-root"
    local ref="${root}/.apm/packages/common/.apm/skills/agent-skills-review/references"
    local instr="${root}/.apm/packages/common/.apm/instructions/agent-skills.instructions.md"
    rm -rf "${root}"
    mkdir -p "${ref}" "$(dirname "${instr}")"

    cat > "${ref}/category-structure.md" << 'EOF'
# Structural Checks (S)

**S-01 (SHOULD): Fixture rule with an explicit category level**
EOF
    printf '# Agent Skills Review Checklist\n' > "${ref}/common-checklist.md"

    cat > "${instr}" << 'EOF'
# Agent Skills Instructions

## Guidelines

### Structural Checks (S)
- S-01 (MUST): Fixture rule with an explicit category level

## Testing and Validation
EOF

    run bash -c "cd '${root}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]
    grep -q 'S-01 (SHOULD): Fixture rule with an explicit category level' "${instr}"
}

@test "sync_guidelines reports skipped skills instead of a plain sync completed" {
    local root="${BATS_TEST_TMPDIR}/skipped-root"
    rm -rf "${root}"
    mkdir -p "${root}/.apm/packages/common/.apm/instructions"
    printf '# T\n\n## Guidelines\n\nx\n\n## Testing and Validation\n' \
        > "${root}/.apm/packages/common/.apm/instructions/agent-skills.instructions.md"

    run --separate-stderr bash -c "cd '${root}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $stderr == *"WARN: skipping agent-skills-review (references dir not found"* ]]
    [[ $output == *"sync completed with "*" skipped skill(s)"* ]]
    [[ $output != "sync completed" ]]
}

@test "sync_guidelines warns when the instructions file has no Guidelines block" {
    local root="${BATS_TEST_TMPDIR}/noblock-root"
    local ref="${root}/.apm/packages/common/.apm/skills/agent-skills-review/references"
    local instr="${root}/.apm/packages/common/.apm/instructions/agent-skills.instructions.md"
    rm -rf "${root}"
    mkdir -p "${ref}" "$(dirname "${instr}")"
    printf '# Structural Checks (S)\n\n**S-01 (MUST): Fixture rule**\n' > "${ref}/category-structure.md"
    printf '# Agent Skills Review Checklist\n' > "${ref}/common-checklist.md"
    printf '# Agent Skills Instructions\n\nNo guidelines block here.\n' > "${instr}"

    run --separate-stderr bash -c "cd '${root}' && perl '${SYNC_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $stderr == *"no '## Guidelines'"* ]]
}
