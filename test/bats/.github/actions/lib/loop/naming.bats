#!/usr/bin/env bats

# Tests for the function naming rule of .github/actions/lib/loop/ and .github/actions/<action>/lib/internal/ (.github/actions/CLAUDE.md)
#
# Use cases:
# - every function in a shared lib/loop/<stem>.sh starts with <stem>_ (main is the only exception)
# - every function in an action lib/internal/<stem>.sh starts with <stem>_ (main is the only exception)
# - no validate_*.sh remains in lib/loop: validators are check_*.sh
# - every .github/actions script orders its functions show_usage, parse_arguments, then a-z, then main

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

@test "every .github/actions script orders its functions show_usage, parse_arguments, a-z, main" {
    local file listed want bad=""
    while IFS= read -r file; do
        listed="$(sed -nE 's/^(function ([A-Za-z0-9_]+)|([A-Za-z0-9_]+) *\(\)) *(\(\))? *\{.*/\2\3/p' "${file}")"
        [[ -n ${listed} ]] || continue
        want="$(
            grep -x show_usage <<< "${listed}" || true
            grep -x parse_arguments <<< "${listed}" || true
            grep -vxE 'show_usage|parse_arguments|main' <<< "${listed}" | LC_ALL=C sort || true
            grep -x main <<< "${listed}" || true
        )"
        [[ ${listed} == "${want}" ]] || bad+="${file#"$(bats_workspace_root)"/}"$'\n'
    done < <(find "$(bats_workspace_root)/.github/actions" -name '*.sh' | sort)
    [ -z "${bad}" ] || {
        printf 'functions out of order:\n%s' "${bad}" >&2
        return 1
    }
}

@test "every function in a shared lib/loop script starts with the file stem" {
    local lib file stem name bad=""
    lib="$(bats_workspace_root)/.github/actions/lib/loop"
    for file in "${lib}"/*.sh; do
        stem="$(basename "${file}" .sh)"
        stem="${stem#_}"
        while IFS= read -r name; do
            [[ ${name} == "main" || ${name} == "${stem}_"* ]] && continue
            bad+="${stem}.sh: ${name}"$'\n'
        done < <(sed -nE 's/^function ([A-Za-z0-9_]+).*/\1/p' "${file}")
    done
    [ -z "${bad}" ] || {
        printf '%s' "${bad}" >&2
        return 1
    }
}

@test "every function in an action lib/internal script starts with the file stem" {
    local file stem name bad=""
    for file in "$(bats_workspace_root)"/.github/actions/*/lib/internal/*.sh; do
        stem="$(basename "${file}" .sh)"
        stem="${stem#_}"
        while IFS= read -r name; do
            [[ ${name} == "main" || ${name} == "${stem}_"* ]] && continue
            bad+="${file#"$(bats_workspace_root)"/}: ${name}"$'\n'
        done < <(sed -nE 's/^function ([A-Za-z0-9_]+).*/\1/p' "${file}")
    done
    [ -z "${bad}" ] || {
        printf '%s' "${bad}" >&2
        return 1
    }
}

@test "no validate_*.sh remains in lib/loop" {
    local lib
    lib="$(bats_workspace_root)/.github/actions/lib/loop"
    [ -z "$(find "${lib}" -maxdepth 1 -name 'validate_*.sh')" ]
}
