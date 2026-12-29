#!/usr/bin/env bats
# shellcheck disable=SC2016 # mock bodies expand when the mock runs

# Tests for .github/workflows/ci-nodejs.yaml
#
# Use cases:
# - every job enables Corepack with the same step
# - a Node.js that bundles Corepack is used as it is
# - a Node.js without Corepack gets the pinned corepack before it is enabled
# - a corepack of another Node.js installation on PATH does not count as bundled
# - a failed corepack install fails the step

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"
# shellcheck disable=SC1091
source "${_bats_support}/support/workflow.bash"

WORKFLOW="$(bats_workspace_root)/.github/workflows/ci-nodejs.yaml"

setup() {
    export CALLS="${BATS_TEST_TMPDIR}/calls" COREPACK_VERSION="1.2.3"
    : > "${CALLS}"
    NODE_BIN="${BATS_TEST_TMPDIR}/node/bin"
    OTHER_BIN="${BATS_TEST_TMPDIR}/other/bin"
    mkdir -p "${NODE_BIN}" "${OTHER_BIN}"
    mock_command "${NODE_BIN}/node" 'exit 0'
    # npm install -g puts the package next to node
    mock_command "${NODE_BIN}/npm" 'echo "npm $*" >> "${CALLS}"
printf "#!/bin/bash\necho \"corepack \$*\" >> \"\${CALLS}\"\n" > "$(dirname "$0")/corepack"
chmod +x "$(dirname "$0")/corepack"'
    workflow_run_block "${WORKFLOW}" "Enable Corepack" > "${BATS_TEST_TMPDIR}/step.sh"
}

# Write a mock command; $1 path, $2 body
mock_command() {
    printf '#!/bin/bash\n%s\n' "$2" > "$1"
    chmod +x "$1"
}

# Run the step with only the mocks and the system tools on PATH
run_step() {
    run env PATH="${NODE_BIN}:${OTHER_BIN}:/usr/bin:/bin" bash -e "${BATS_TEST_TMPDIR}/step.sh"
}

@test "a corepack of another Node.js installation does not count as bundled" {
    mock_command "${OTHER_BIN}/corepack" 'echo "other corepack $*" >> "${CALLS}"'
    run_step
    [ "${status}" -eq 0 ]
    [ "$(cat "${CALLS}")" = $'npm install -g corepack@1.2.3\ncorepack enable' ]
}

@test "a failed corepack install fails the step" {
    mock_command "${NODE_BIN}/npm" 'exit 7'
    mock_command "${OTHER_BIN}/corepack" 'echo "other corepack $*" >> "${CALLS}"'
    run_step
    [ "${status}" -eq 7 ]
    [ ! -s "${CALLS}" ]
}

@test "a Node.js that bundles Corepack is used as it is" {
    mock_command "${NODE_BIN}/corepack" 'echo "corepack $*" >> "${CALLS}"'
    run_step
    [ "${status}" -eq 0 ]
    [ "$(cat "${CALLS}")" = "corepack enable" ]
}

@test "a Node.js without Corepack gets the pinned corepack before it is enabled" {
    run_step
    [ "${status}" -eq 0 ]
    [ "$(cat "${CALLS}")" = $'npm install -g corepack@1.2.3\ncorepack enable' ]
}

@test "every job enables Corepack with the same step" {
    local blocks
    blocks="$(awk '
        /- name: Enable Corepack$/ { on = 1; block = ""; next }
        on && /- name: / { print block; on = 0 }
        on { block = block $0 "|" }
    ' "${WORKFLOW}")"
    [ "$(wc -l <<< "${blocks}")" -eq 3 ]
    [ "$(sort -u <<< "${blocks}" | wc -l)" -eq 1 ]
}
