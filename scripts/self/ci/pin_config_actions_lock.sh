#!/bin/bash
#######################################
# Description:
#   Not part of this repository's release: lockfiles are not adopted here (see
#   docs/explanation/github-workflows-design.md). Run it only in a repository whose workflows are
#   onboarded in .github/workflows/actions.lock; it rewrites the step refs of every workflow to a tag.
#   Move the y-miyazaki/config composite actions of workflows to a release tag and re-pin the lockfile.
#   A workflow in .github/workflows/ references config actions by tag (no SHA and no "# vX.Y.Z"
#   comment) because .github/workflows/actions.lock holds the commit SHAs, so pin_config_actions.sh
#   does not touch them. This script sets the tag, re-pins the lockfile entries with
#   gh actions-lock (which also onboards a workflow added since the last release), verifies the
#   whole lockfile, and commits.
#
# Usage:
#   bash scripts/self/ci/pin_config_actions_lock.sh [TAG] [--dry-run] [--no-push]
#
# Design Rules:
#   - Run after pin_config_actions.sh pushed the release tag: the lockfile resolves the tag on
#     GitHub, so the tag must exist on origin (checked before anything is edited).
#   - Targets are all .github/workflows/*.yaml files, so a workflow added since the last release is
#     onboarded even when it calls no config composite action; the lockfile itself is never parsed here.
#   - Only "uses: y-miyazaki/config/.github/actions/..." lines are rewritten. Reusable workflow
#     calls (.github/workflows/) are not locked by the lockfile and keep their SHA pins.
#   - Commits only the target workflows and .github/workflows/actions.lock, never other changes:
#     it refuses to run when those files already have uncommitted edits.
#   - A ref that could not be set to the tag (for example a quoted ref) fails the run before the
#     lockfile is touched.
#
# Output:
#   One commit "chore: lock config actions to <TAG>" and an optional push to origin
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
[[ ${BASH_SOURCE[0]} == */* ]] || SCRIPT_DIR="."
SCRIPT_DIR="$(cd "${SCRIPT_DIR:-/}" && pwd)"
# shellcheck source=./lib/git_release.sh
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/lib/git_release.sh"

#######################################
# Global variables
#######################################
DRY_RUN=false
LOCKFILE=".github/workflows/actions.lock"
NO_PUSH=false
TAG=""

#######################################
# show_usage: Display script usage
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Usage text to stdout
#
# Returns:
#   Exits 0
#######################################
function show_usage {
    cat << EOF
Usage: $(basename "$0") [TAG] [--dry-run] [--no-push]

Move y-miyazaki/config composite actions of the workflows to TAG and re-pin
.github/workflows/actions.lock. TAG defaults to the latest v-prefixed tag and must exist on origin.

Options:
  -h, --help     Display this help message
  --dry-run      Print the target workflows and planned steps without editing or committing
  --no-push      Commit locally without pushing to origin

Examples:
  bash scripts/self/ci/pin_config_actions_lock.sh
  bash scripts/self/ci/pin_config_actions_lock.sh v1.12.3 --no-push
EOF
    exit 0
}

#######################################
# parse_arguments: Parse CLI options
#
# Globals:
#   DRY_RUN - Set to true when --dry-run is passed
#   NO_PUSH - Set to true when --no-push is passed
#   TAG     - Optional release tag (for example v1.12.3)
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   Error on stderr for an unknown option or a second TAG
#
# Returns:
#   0 on success; exits 1 on unknown options or duplicate TAG
#######################################
function parse_arguments {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h | --help)
                show_usage
                ;;
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --no-push)
                NO_PUSH=true
                shift
                ;;
            --*)
                echo "Unknown option: $1" >&2
                exit 1
                ;;
            *)
                if [[ -n ${TAG} ]]; then
                    echo "Unexpected argument: $1" >&2
                    exit 1
                fi
                TAG="$1"
                shift
                ;;
        esac
    done
}

#######################################
# apply_tag: Rewrite config composite action refs to the tag
#
# Globals:
#   None
#
# Arguments:
#   $1 - Tag to write
#   $@ - Workflow files to rewrite
#
# Outputs:
#   None
#
# Returns:
#   0
#######################################
function apply_tag {
    local tag="$1"
    local file

    shift
    for file in "$@"; do
        TAG="${tag}" perl -pi -e \
            's/^(\s*(?:-\s+)?uses:\s*y-miyazaki\/config\/\.github\/actions\/\S+?)\@[^\s#]+(?:[ \t]+#.*)?[ \t]*$/$1\@$ENV{TAG}/' \
            "${file}"
    done
}

#######################################
# check_applied: Fail when a config composite action ref is not on the tag after apply_tag
#
# Globals:
#   None
#
# Arguments:
#   $1 - Tag every config composite action ref must use
#   $@ - Workflow files to check
#
# Outputs:
#   Offending lines on stderr
#
# Returns:
#   0 when every ref is on the tag; 1 otherwise
#######################################
function check_applied {
    local tag="$1"
    local file line rc=0

    shift
    for file in "$@"; do
        while IFS= read -r line; do
            echo "Could not set ${tag} in ${file}: ${line}" >&2
            rc=1
        done < <(grep -E "^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*[\"']?y-miyazaki/config/\.github/actions/" "${file}" | grep -Ev "@${tag//./\\.}[[:space:]]*$" || true)
    done
    return "${rc}"
}

#######################################
# latest_tag: Print the highest v-prefixed semantic version tag
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Tag on stdout (empty when there is none)
#
# Returns:
#   0
#######################################
function latest_tag {
    git tag -l 'v[0-9]*.[0-9]*.[0-9]*' | sort -V | tail -1
}

#######################################
# list_workflows: Print the workflow files of the repository
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   One workflow path per line on stdout (empty when there is none)
#
# Returns:
#   0
#######################################
function list_workflows {
    local file
    for file in .github/workflows/*.yaml; do
        [[ -f ${file} ]] && echo "${file}"
    done
    return 0
}

#######################################
# require_tools: Exit when a required command is missing
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Error on stderr naming the missing command
#
# Returns:
#   0; exits 1 when a command is missing
#######################################
function require_tools {
    local tool
    for tool in gh git perl; do
        if ! command -v "${tool}" > /dev/null 2>&1; then
            echo "Required command not found: ${tool}" >&2
            exit 1
        fi
    done
}

#######################################
# main: Entry point
#
# Globals:
#   DRY_RUN  - Plan only when true
#   LOCKFILE - Lockfile path committed with the workflows
#   NO_PUSH  - Skip the push when true
#   TAG      - Release tag (defaults to the latest tag)
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   Progress on stdout; errors on stderr
#
# Returns:
#   0 on success; exits 1 on a missing tag, tool, or failed lockfile step
#######################################
function main {
    local listed root
    local -a targets=()

    parse_arguments "$@"
    require_tools

    root="$(git rev-parse --show-toplevel 2> /dev/null || true)"
    if [[ -z ${root} ]]; then
        echo "Repository not found" >&2
        exit 1
    fi
    cd "${root}"

    git fetch --tags origin 2> /dev/null || echo "[warn] git fetch --tags failed; the default TAG may be older than the latest release" >&2
    if [[ ${DRY_RUN} != true && ${NO_PUSH} != true ]]; then
        rebase_onto_origin || exit 1
    fi
    [[ -n ${TAG} ]] || TAG="$(latest_tag)"
    if [[ -z ${TAG} ]]; then
        echo "No release tag found; pass TAG" >&2
        exit 1
    fi
    if ! git ls-remote --exit-code --tags origin "refs/tags/${TAG}" > /dev/null 2>&1; then
        echo "Tag ${TAG} does not exist on origin; run pin_config_actions.sh first" >&2
        exit 1
    fi

    listed="$(list_workflows)"
    if [[ -n ${listed} ]]; then
        mapfile -t targets <<< "${listed}"
    fi
    echo "tag:     ${TAG}"
    echo "targets: ${#targets[@]}"
    if [[ ${#targets[@]} -eq 0 ]]; then
        echo "No workflow found under .github/workflows."
        return 0
    fi
    printf '  %s\n' "${targets[@]}"

    if [[ ${DRY_RUN} == true ]]; then
        echo "[dry-run] set ${TAG}, gh actions-lock, verify, commit"
        return 0
    fi

    if [[ -n "$(git status --porcelain -- "${targets[@]}" "${LOCKFILE}")" ]]; then
        echo "Uncommitted changes in the target workflows or ${LOCKFILE}; commit or stash them first" >&2
        exit 1
    fi

    apply_tag "${TAG}" "${targets[@]}"
    check_applied "${TAG}" "${targets[@]}" || exit 1
    if ! gh actions-lock --no-interactive "${targets[@]}" || ! gh actions-lock --verify "${targets[@]}"; then
        echo "gh actions-lock failed; the workflows and ${LOCKFILE} stay modified (review with git diff, undo with git checkout)" >&2
        exit 1
    fi

    git add -- "${targets[@]}" "${LOCKFILE}"
    if git diff --cached --quiet -- "${targets[@]}" "${LOCKFILE}"; then
        echo "Nothing to commit: already on ${TAG}."
        return 0
    fi
    git commit --no-verify -m "chore: lock config actions to ${TAG}" -- "${targets[@]}" "${LOCKFILE}"
    if [[ ${NO_PUSH} != true ]]; then
        git push origin HEAD
    fi
    echo "Done."
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
