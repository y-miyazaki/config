#!/bin/bash
#######################################
# Description:
#   Run the precheck, test or audit task for every package.json under a workspace.
#
# Usage:
#   MODE=test WORKSPACE_PATH=nodejs/app bash run.sh
#
# Design Rules:
#   - MODE must be precheck, test or audit; anything else exits 1
#   - Self-contained: the helpers below are the one definition of package manager and pnpm version resolution, install and the three tasks
#   - pnpm on PATH must be a real pnpm 11 or later, not a Corepack shim (pnpm with does not work under Corepack)
#
# Output:
#   Progress on stdout; audit reports under <WORKSPACE_PATH>/security/
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

#######################################
# install_dependencies: Install project dependencies from the lockfile
#
# Arguments:
#   $1 - package manager (npm or pnpm)
#
# Returns:
#   Exit status of the install command
#######################################
function install_dependencies {
    if [[ $1 == "pnpm" ]]; then
        run_package_manager pnpm install --frozen-lockfile
    else
        run_package_manager npm ci
    fi
}

#######################################
# list_package_jsons: Print every package.json below the workspace, skipping build and vendor trees
#
# Globals:
#   WORKSPACE_PATH
#
# Outputs:
#   One path per line
#######################################
function list_package_jsons {
    find "${WORKSPACE_PATH}" -name package.json -type f \
        ! -path '*/node_modules/*' \
        ! -path '*/node_modules.bak/*' \
        ! -path '*/dist/*' \
        ! -path '*/build/*' \
        ! -path '*/.git/*'
}

#######################################
# project_audit: Write text and JSON audit reports, then return the first failing audit status
#
# Globals:
#   AUDIT_LEVEL, GITHUB_WORKSPACE, WORKSPACE_PATH
#
# Arguments:
#   $1 - project directory
#   $2 - package manager
#
# Returns:
#   Audit status (text report first, then JSON report)
#######################################
function project_audit {
    local report="${GITHUB_WORKSPACE}/${WORKSPACE_PATH}/security/pkg-audit-${1//\//-}"
    local level_flag="--audit-level=${AUDIT_LEVEL}"
    local txt_rc=0
    local json_rc=0

    run_package_manager "$2" audit "${level_flag}" > "${report}.txt" || txt_rc=$?
    run_package_manager "$2" audit "${level_flag}" --json > "${report}.json" || json_rc=$?
    if [[ ${txt_rc} -ne 0 ]]; then
        return "${txt_rc}"
    fi
    return "${json_rc}"
}

#######################################
# project_precheck: Fail when the lockfile is missing or out of sync with package.json
#
# Arguments:
#   $1 - project directory
#   $2 - package manager
#
# Outputs:
#   Failure reason on stdout
#
# Returns:
#   0 when in sync; 1 otherwise
#######################################
function project_precheck {
    local lockfile="package-lock.json"
    local lock_only_flag="--package-lock-only"

    if [[ $2 == "pnpm" ]]; then
        lockfile="pnpm-lock.yaml"
        lock_only_flag="--lockfile-only"
    fi
    if [[ ! -f ${lockfile} ]]; then
        echo "${lockfile} not found in $1"
        return 1
    fi
    run_package_manager "$2" install "${lock_only_flag}"
    if ! git diff --exit-code -- "${lockfile}"; then
        echo "${lockfile} is out of sync in $1. Run '$2 install' locally and commit the changes."
        return 1
    fi
}

#######################################
# project_test: Run the project tests
#
# Arguments:
#   $1 - project directory
#   $2 - package manager
#
# Returns:
#   Test command status
#######################################
function project_test {
    run_package_manager "$2" test
}

#######################################
# read_package_manager_pin: Print the package manager a package.json declares
#
# Arguments:
#   $1 - package.json path
#
# Outputs:
#   The packageManager field, else pnpm@<version or range> from devEngines.packageManager; empty when it declares neither
#
# Returns:
#   Exit status of jq (non-zero for invalid JSON)
#######################################
function read_package_manager_pin {
    jq -r '
        if (.packageManager | type) == "string" then .packageManager
        else [.devEngines.packageManager?] | flatten | map(select(.name? == "pnpm")) | first
            | if . then "pnpm@\(.version // "")" else empty end
        end' "$1"
}

#######################################
# resolve_package_manager: Print npm or pnpm for a project
#
# Globals:
#   PACKAGE_MANAGER - auto, npm or pnpm (default auto)
#
# Arguments:
#   $1 - project directory
#
# Outputs:
#   npm or pnpm on stdout
#
# Returns:
#   0
#######################################
function resolve_package_manager {
    local project_dir="$1"
    local requested="${PACKAGE_MANAGER:-auto}"

    if [[ ${requested} != "auto" ]]; then
        # Anything but pnpm runs through npm
        [[ ${requested} == "pnpm" ]] && printf 'pnpm' || printf 'npm'
    elif [[ -f "${project_dir}/pnpm-lock.yaml" ]]; then
        printf 'pnpm'
    elif [[ -f "${project_dir}/package-lock.json" ]]; then
        printf 'npm'
    elif grep -q '"packageManager"[[:space:]]*:[[:space:]]*"pnpm@' "${project_dir}/package.json"; then
        printf 'pnpm'
    else
        printf 'npm'
    fi
}

#######################################
# resolve_pnpm_version: Print the pnpm version to run the project in the current directory with
#
# The nearest package.json that declares a package manager decides, from the
# project up to the repository root, so that a pin at the root covers its projects.
#
# Globals:
#   GITHUB_WORKSPACE - repository root, where the search stops
#   PNPM_VERSION - explicit version (optional)
#
# Outputs:
#   The version or range; empty when the project's own package.json pins pnpm, because pnpm switches to that version itself
#
# Returns:
#   0; non-zero when a package.json cannot be read
#######################################
function resolve_pnpm_version {
    local dir="${PWD}"
    local pin=""

    if [[ -n ${PNPM_VERSION:-} ]]; then
        printf '%s' "${PNPM_VERSION}"
        return 0
    fi
    while true; do
        if [[ -f "${dir}/package.json" ]]; then
            pin=$(read_package_manager_pin "${dir}/package.json") || return 1
        fi
        if [[ -n ${pin} || ${dir} == "${GITHUB_WORKSPACE:-/}" || ${dir} == "/" ]]; then
            break
        fi
        dir=$(dirname "${dir}")
    done
    if [[ ${pin} == pnpm@* && ${dir} == "${PWD}" ]]; then
        return 0
    fi
    [[ ${pin} == pnpm@?* ]] || pin="pnpm@9.15.0"
    pin="${pin#pnpm@}"
    printf '%s' "${pin%%+*}"
}

#######################################
# run_package_manager: Run npm or the pnpm version of the project in the current directory
#
# Globals:
#   PNPM_VERSION - explicit pnpm version (optional)
#
# Arguments:
#   $1 - package manager (npm or pnpm)
#   $@ - its arguments
#
# Returns:
#   Exit status of the package manager
#######################################
function run_package_manager {
    local pm="$1"
    local version=""
    shift

    if [[ ${pm} == "pnpm" ]]; then
        version=$(resolve_pnpm_version) || return 1
    fi
    if [[ -n ${version} ]]; then
        pnpm with "${version}" "$@"
    else
        "${pm}" "$@"
    fi
}

#######################################
# run_projects: Run one task for every project; audit keeps going and reports the last failure
#
# Globals:
#   MODE - precheck, test or audit
#   WORKSPACE_PATH
#
# Arguments:
#   None
#
# Outputs:
#   Progress lines on stdout
#
# Returns:
#   0 when every project passes; non-zero on a failure or when no package.json exists
#######################################
function run_projects {
    local pkg_json=""
    local project_dir=""
    local pm=""
    local count=0
    local rc=0
    local final_rc=0

    if [[ ${MODE} == "audit" ]]; then
        mkdir -p "${WORKSPACE_PATH}/security"
    fi

    while IFS= read -r pkg_json; do
        project_dir=$(dirname "${pkg_json}")
        project_dir=${project_dir#./}
        count=$((count + 1))
        pm=$(resolve_package_manager "${project_dir}")
        echo "${MODE} project ${count}: ${project_dir} (${pm})"

        # errexit is off around the subshell so a failing audit still writes its reports;
        # the subshell sets its own errexit and exits with the task status.
        set +e
        (
            set -e
            cd "${project_dir}"
            # precheck only compares the lockfile; installing first would hide its own messages behind npm ci's
            if [[ ${MODE} != "precheck" ]]; then
                install_dependencies "${pm}"
            fi
            "project_${MODE}" "${project_dir}" "${pm}"
        ) < /dev/null # a task that reads stdin would swallow the remaining project paths
        rc=$?
        set -e
        if [[ ${rc} -ne 0 ]]; then
            if [[ ${MODE} != "audit" ]]; then
                return "${rc}"
            fi
            echo "::warning::Audit failed for ${project_dir} (exit ${rc})"
            final_rc=${rc}
        fi
    done < <(list_package_jsons)

    if [[ ${count} -eq 0 ]]; then
        echo "No package.json found under workspace: ${WORKSPACE_PATH}"
        return 1
    fi
    echo "${MODE} completed for ${count} project(s) in ${WORKSPACE_PATH}"
    return "${final_rc}"
}

#######################################
# main: Validate MODE and run the task
#
# Globals:
#   MODE
#
# Returns:
#   Exit status of run_projects; 1 for an unknown mode
#######################################
function main {
    case "${MODE:-}" in
        precheck | test | audit) ;;
        *)
            echo "::error::mode must be precheck, test or audit: ${MODE:-}" >&2
            return 1
            ;;
    esac
    # The setup action points PNPM_HOME at its own directory; without it pnpm uses its
    # default store, the one the caller caches
    unset PNPM_HOME
    run_projects
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
