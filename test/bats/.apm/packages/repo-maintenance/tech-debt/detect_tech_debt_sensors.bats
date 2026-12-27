#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034

# Tests for .apm/packages/repo-maintenance/.apm/skills/tech-debt/scripts/detect_tech_debt_sensors.sh
#
# Use cases:
# - ensure_markdown_link_check installs into the per-user cache (XDG_CACHE_HOME, else ~/.cache), never into the shared TMPDIR

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_apm_skill tech-debt detect_tech_debt.sh
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    printf '#!/bin/bash\nexit 0\n' > "${BATS_TEST_TMPDIR}/bin/node"
    # Mock npm: "install --prefix <dir> <package>" only creates the CLI below <dir>
    cat > "${BATS_TEST_TMPDIR}/bin/npm" << 'EOF'
#!/bin/bash
[[ $1 == install ]] || exit 0
mkdir -p "$3/node_modules/.bin"
printf '#!/bin/bash\n' > "$3/node_modules/.bin/markdown-link-check"
chmod +x "$3/node_modules/.bin/markdown-link-check"
EOF
    chmod +x "${BATS_TEST_TMPDIR}/bin/"*
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
    unset TECH_DEBT_SKIP_MLC
    WARNINGS=()
}

@test "ensure_markdown_link_check installs into the per-user cache" {
    local cli
    export HOME="${BATS_TEST_TMPDIR}/home" TMPDIR="${BATS_TEST_TMPDIR}/shared" XDG_CACHE_HOME="${BATS_TEST_TMPDIR}/xdg"
    mkdir -p "${TMPDIR}"

    ensure_markdown_link_check cli
    [[ ${cli} == "${XDG_CACHE_HOME}/tech-debt-mlc/"*"/node_modules/.bin/markdown-link-check" ]]

    unset XDG_CACHE_HOME
    ensure_markdown_link_check cli
    [[ ${cli} == "${HOME}/.cache/tech-debt-mlc/"* ]]
    [ -z "$(ls -A "${TMPDIR}")" ]
}
