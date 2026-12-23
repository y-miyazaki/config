#!/usr/bin/env bats

# Tests for the calls of config reusable workflows in .github/workflows/*.yaml and .github/workflows/example/*.yaml
#
# Use cases:
# - every with: key and secrets: key a caller passes is declared by the called workflow in this tree (GitHub rejects an undeclared one at load time)
# - every required input and secret of the called workflow is passed

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    WORKFLOW_DIR="$(bats_workspace_root)/.github/workflows"
}

# declared <workflow>: print "<inputs|secrets> <key> <required true|false>" for on.workflow_call
declared() {
    awk '
        function flush() { if (key != "") print kind, key, required; key = "" }
        /^[^ #]/ { flush(); in_call = 0; kind = "" }
        /^  workflow_call:/ { in_call = 1; next }
        !in_call { next }
        /^    [a-z]+:/ { flush(); kind = $1; sub(":", "", kind); next }
        kind != "inputs" && kind != "secrets" { next }
        /^      [A-Za-z0-9_]+:/ { flush(); key = $1; sub(":", "", key); required = "false"; next }
        /^        required: true/ { required = "true" }
        END { flush() }
    ' "$1"
}

# passed <workflow>: print "<job> <called file> <inputs|secrets|call> <key>" for every job that calls a config reusable workflow
passed() {
    awk '
        function flush(i) { if (callee != "") { print job, callee, "call", "-"; for (i = 1; i <= n; i++) print job, callee, keys[i] } callee = ""; n = 0; kind = "" }
        /^jobs:/ { in_jobs = 1; next }
        !in_jobs { next }
        /^  [A-Za-z0-9_-]+:/ { flush(); job = $1; sub(":", "", job); next }
        /^    uses: y-miyazaki\/config\/\.github\/workflows\// { callee = $2; sub(/@.*/, "", callee); sub(/.*\//, "", callee); next }
        /^    [a-z-]+:/ { kind = ($1 == "with:") ? "inputs" : ($1 == "secrets:") ? "secrets" : ""; next }
        kind != "" && /^      [A-Za-z0-9_]+:/ { key = $1; sub(":", "", key); keys[++n] = kind " " key }
        END { flush() }
    ' "$1"
}

@test "every caller passes only declared keys and every required key" {
    local f job callee kind key required calls declared_keys bad="" checked=0
    for f in "${WORKFLOW_DIR}"/*.yaml "${WORKFLOW_DIR}"/example/*.yaml; do
        calls="$(passed "${f}")"
        [[ -n ${calls} ]] || continue
        while read -r job callee kind key; do
            declared_keys="$(declared "${WORKFLOW_DIR}/${callee}")"
            if [[ ${kind} != "call" ]]; then
                grep -qE "^${kind} ${key} " <<< "${declared_keys}" || bad+="${f##*/workflows/} (${job}): ${callee} does not declare ${kind} ${key}"$'\n'
                continue
            fi
            checked=$((checked + 1))
            while read -r kind key required; do
                [[ ${required} == "true" ]] || continue
                grep -qxF "${job} ${callee} ${kind} ${key}" <<< "${calls}" || bad+="${f##*/workflows/} (${job}): required ${kind} ${key} of ${callee} is not passed"$'\n'
            done <<< "${declared_keys}"
        done <<< "${calls}"
    done
    [ -z "${bad}" ] || {
        echo "${bad}" >&2
        return 1
    }
    [ "${checked}" -gt 50 ]
}
