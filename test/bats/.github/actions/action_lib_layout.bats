#!/usr/bin/env bats
# shellcheck disable=SC2016 # source lines are matched as literal text, not expanded

# Tests for the lib layout and loading rule of every .github/actions/<action>/lib/ (.github/workflows/CLAUDE.md, Loading shared libraries)
#
# Use cases:
# - action.yml never runs or sources a file under lib/internal/
# - every file directly under <action>/lib/ is referenced by that action's action.yml
# - lib/internal is the only subdirectory an action's lib/ may have
# - an entry script sources only internal/_init.sh; an internal library sources nothing
# - _init.sh loads the shared loader first, then its own libraries in a-z order, nothing from another action
# - every internal library is loaded by its action's _init.sh

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ACTIONS_ROOT="$(bats_workspace_root)/.github/actions"
}

@test "action.yml never runs or sources a file under lib/internal/" {
    local yml hits=""
    for yml in "${ACTIONS_ROOT}"/*/action.yml; do
        grep -v '^\s*#' "${yml}" | grep -q 'lib/internal/' && hits+=" ${yml#"${ACTIONS_ROOT}"/}"
    done
    [ -z "${hits}" ] || {
        echo "action.yml references lib/internal/:${hits}" >&2
        false
    }
}

@test "every file directly under an action lib/ is referenced by that action.yml" {
    local dir action f name hits=""
    for dir in "${ACTIONS_ROOT}"/*/lib; do
        action="$(dirname "${dir}")"
        [[ $(basename "${action}") == "lib" ]] && continue
        for f in "${dir}"/*; do
            [[ -f ${f} ]] || continue
            name="$(basename "${f}")"
            grep -qF "lib/${name}" "${action}/action.yml" || hits+=" ${action#"${ACTIONS_ROOT}"/}/lib/${name}"
        done
    done
    [ -z "${hits}" ] || {
        echo "not referenced by action.yml (move to lib/internal/):${hits}" >&2
        false
    }
}

@test "lib/internal is the only subdirectory an action lib/ may have" {
    local dir action sub hits=""
    for dir in "${ACTIONS_ROOT}"/*/lib; do
        action="$(dirname "${dir}")"
        [[ $(basename "${action}") == "lib" ]] && continue
        for sub in "${dir}"/*/; do
            [[ -d ${sub} ]] || continue
            [[ $(basename "${sub}") == "internal" ]] || hits+=" ${sub#"${ACTIONS_ROOT}"/}"
        done
    done
    [ -z "${hits}" ] || {
        echo "unexpected subdirectory:${hits}" >&2
        false
    }
}

@test "an action entry script that sources anything sources only internal/_init.sh" {
    local f hits=""
    for f in "${ACTIONS_ROOT}"/*/lib/*.sh; do
        [[ ${f} == "${ACTIONS_ROOT}/lib/"* ]] && continue
        while IFS= read -r line; do
            [[ ${line} == 'source "${SCRIPT_DIR}/internal/_init.sh"' ]] || hits+=" ${f#"${ACTIONS_ROOT}"/}: ${line}"$'\n'
        done < <(grep -E '^[[:space:]]*source ' "${f}" | sed -E 's/^[[:space:]]+//')
    done
    [ -z "${hits}" ] || {
        echo "${hits}" >&2
        false
    }
}

@test "an internal library sources nothing and an internal executable sources only its _init.sh" {
    local f hits=""
    for f in "${ACTIONS_ROOT}"/*/lib/internal/*.sh; do
        [[ $(basename "${f}") == "_init.sh" ]] && continue
        while IFS= read -r line; do
            if grep -qE '^if \[\[ \$\{BASH_SOURCE\[0\]\} == "\$\{0\}" \]\]' "${f}" \
                && [[ ${line} == 'source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/_init.sh"' ]]; then
                continue
            fi
            hits+=" ${f#"${ACTIONS_ROOT}"/}: ${line}"$'\n'
        done < <(grep -E '^[[:space:]]*source ' "${f}" | sed -E 's/^[[:space:]]+//')
    done
    [ -z "${hits}" ] || {
        echo "${hits}" >&2
        false
    }
}

@test "_init.sh loads the shared loader first, then its own libraries in a-z order, and nothing from another action" {
    local f listed own sorted hits=""
    for f in "${ACTIONS_ROOT}"/*/lib/internal/_init.sh; do
        listed="$(grep -E '^source ' "${f}")"
        [[ $(head -n 1 <<< "${listed}") == 'source "${LIB_DIR}/../../../lib/'* ]] || hits+=" ${f#"${ACTIONS_ROOT}"/}: shared loader is not first"$'\n'
        own="$(tail -n +2 <<< "${listed}")"
        sorted="$(LC_ALL=C sort <<< "${own}")"
        [[ ${own} == "${sorted}" ]] || hits+=" ${f#"${ACTIONS_ROOT}"/}: own libraries are not in a-z order"$'\n'
        if grep -vF '"${LIB_DIR}/../../../lib/' <<< "${listed}" | grep -qE '\.\./'; then
            hits+=" ${f#"${ACTIONS_ROOT}"/}: loads a file outside its own lib/internal"$'\n'
        fi
        if [[ -n ${own} ]] && grep -vqE '^source "\$\{LIB_DIR\}/[a-z_]+\.sh"$' <<< "${own}"; then
            hits+=" ${f#"${ACTIONS_ROOT}"/}: unexpected source line"$'\n'
        fi
    done
    [ -z "${hits}" ] || {
        echo "${hits}" >&2
        false
    }
}

@test "every internal library is loaded by its action's _init.sh" {
    local f dir name hits=""
    for f in "${ACTIONS_ROOT}"/*/lib/internal/*.sh; do
        dir="$(dirname "${f}")"
        name="$(basename "${f}")"
        [[ ${name} == "_init.sh" ]] && continue
        grep -qE '^if \[\[ \$\{BASH_SOURCE\[0\]\} == "\$\{0\}" \]\]' "${f}" && continue
        grep -qF "source \"\${LIB_DIR}/${name}\"" "${dir}/_init.sh" 2> /dev/null || hits+=" ${f#"${ACTIONS_ROOT}"/}"
    done
    [ -z "${hits}" ] || {
        echo "not loaded by _init.sh:${hits}" >&2
        false
    }
}
