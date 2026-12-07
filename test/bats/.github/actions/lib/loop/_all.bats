#!/usr/bin/env bats

# Tests for .github/actions/lib/loop/_all.sh
#
# Use cases:
# - sourcing _all.sh loads every shared library function and sets LOOP_ACTION_LIB_DIR
# - sourcing _all.sh twice is safe (idempotent guard)
# - every lib/loop/*.sh library is declared in _all.sh, except the entry point export_failure_diag.sh
# - the declarations are in a-z order
# - an action loads the shared libraries only through _all.sh, from its internal/_init.sh or action.yml
# - every lib/loop file is used by two or more actions, directly or through another lib/loop file

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ALL_SH="$(bats_workspace_root)/.github/actions/lib/loop/_all.sh"
    LIB_DIR="$(dirname "${ALL_SH}")"
}

@test "an action loads the shared libraries only through _all.sh, from its _init.sh or action.yml" {
    local root hits
    root="$(bats_workspace_root)/.github/actions"
    hits="$(grep -rnE 'source +"[^"]*lib/loop/[a-z_]+\.sh"|source +"\$\{(loop_action_lib|_loop_action_lib)\}/' "${root}" \
        --include='*.sh' --include='action.yml' \
        | grep -vE '^[^:]*:[0-9]+:\s*#' \
        | grep -v "^${root}/lib/loop/" \
        | grep -vE '^[^:]*/(lib/internal/_init\.sh|action\.yml):[0-9]+:\s*source "[^"]*/lib/loop/_all\.sh"' || true)"
    [ -z "${hits}" ] || {
        echo "${hits}" >&2
        false
    }
}

@test "every lib/loop file is used by two or more actions" {
    local root f name fns other act changed=1 hits=""
    local -A direct=() via=() reach=()
    root="$(bats_workspace_root)/.github/actions"
    # Direct users: action scripts and action.yml that call a function of the file or name its path.
    for f in "${LIB_DIR}"/*; do
        name="$(basename "${f}")"
        [[ ${name} == "_all.sh" ]] && continue
        fns="$(grep -oE '^function [a-z_]+' "${f}" 2> /dev/null | cut -d' ' -f2 | grep -vx main | paste -sd'|')"
        direct[${name}]="$(grep -rlwE "${fns:-^$}|lib/loop/${name//./\\.}" "${root}" --include='*.sh' --include='action.yml' \
            | grep -v "^${LIB_DIR}/" | sed -E "s|^${root}/([^/]+)/.*|\1|" | sort -u | paste -sd' ')"
        via[${name}]="$(grep -lwE "${fns:-^$}" "${LIB_DIR}"/*.sh | grep -v "^${f}$" | xargs -r -n1 basename | paste -sd' ')"
        reach[${name}]="${direct[${name}]}"
    done
    # A file used only by other lib/loop files reaches the actions of those files.
    while ((changed)); do
        changed=0
        for name in "${!reach[@]}"; do
            for other in ${via[${name}]}; do
                for act in ${reach[${other}]:-}; do
                    if [[ " ${reach[${name}]} " != *" ${act} "* ]]; then
                        reach[${name}]+=" ${act}"
                        changed=1
                    fi
                done
            done
        done
    done
    for name in "${!reach[@]}"; do
        # shellcheck disable=SC2086
        set -- ${reach[${name}]}
        (($# >= 2)) || hits+=" ${name} (${reach[${name}]:-none})"
    done
    [ -z "${hits}" ] || {
        echo "used by fewer than two actions; move to that action's lib/:${hits}" >&2
        false
    }
}

@test "every lib/loop library is declared in _all.sh" {
    local f name missing=""
    for f in "${LIB_DIR}"/*.sh; do
        name="$(basename "${f}")"
        case "${name}" in _all.sh | export_failure_diag.sh) continue ;; esac
        grep -qF "source \"\${LOOP_ACTION_LIB_DIR}/${name}\"" "${ALL_SH}" || missing+=" ${name}"
    done
    [ -z "${missing}" ] || {
        echo "not declared in _all.sh:${missing}" >&2
        false
    }
}

@test "sourcing _all.sh loads every library and sets LOOP_ACTION_LIB_DIR" {
    run bash -c 'unset _LOOP_LIB_ALL_LOADED LOOP_ACTION_LIB_DIR; source "'"${ALL_SH}"'"
        printf "%s\n" "${LOOP_ACTION_LIB_DIR}"
        for fn in admission_evaluate check_names_branch outcome_normalize text_split_csv redact_sensitive_text loop_meta_build_block target_tree_resolve; do
            declare -F "${fn}" > /dev/null || { echo "missing ${fn}"; exit 1; }
        done'
    [ "$status" -eq 0 ]
    [[ ${lines[0]} == *"/.github/actions/lib/loop" ]]
}

@test "sourcing _all.sh twice is safe" {
    run bash -c 'unset _LOOP_LIB_ALL_LOADED; source "'"${ALL_SH}"'"; source "'"${ALL_SH}"'"; declare -F text_split_csv'
    [ "$status" -eq 0 ]
}

@test "the declarations in _all.sh are in a-z order" {
    local listed sorted
    listed="$(grep -oE '^source "\$\{LOOP_ACTION_LIB_DIR\}/[a-z_]+\.sh"' "${ALL_SH}")"
    sorted="$(LC_ALL=C sort <<< "${listed}")"
    [ "${listed}" = "${sorted}" ]
}
