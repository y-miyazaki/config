#!/usr/bin/env bats

# Tests for the uses: references of .github/workflows/*.yaml
#
# Use cases:
# - no workflow references a local action or reusable workflow (uses: ./.github/...): consumers cannot resolve it, so it is not portable
# - every call of a y-miyazaki/config reusable workflow or composite action (job level or step) is pinned by a full commit SHA with a version comment

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    WORKFLOW_DIR="$(bats_workspace_root)/.github/workflows"
}

@test "every call of a config reusable workflow or composite action is a full SHA pin with a version comment" {
    local bad
    bad="$(grep -nE '^\s*(- )?uses:\s*y-miyazaki/config/\.github/(workflows|actions)/' "${WORKFLOW_DIR}"/*.yaml | grep -vE '@[0-9a-f]{40} # v[0-9]+\.[0-9]+\.[0-9]+$' || true)"
    [ -z "${bad}" ] || {
        echo "${bad}" >&2
        return 1
    }
}

@test "no workflow references a local action or reusable workflow" {
    local bad
    bad="$(grep -nE '^\s*(- )?uses:\s*\./' "${WORKFLOW_DIR}"/*.yaml || true)"
    [ -z "${bad}" ] || {
        echo "${bad}" >&2
        return 1
    }
}
