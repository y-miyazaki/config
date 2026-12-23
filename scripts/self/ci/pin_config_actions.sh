#!/bin/bash
#######################################
# Description:
#   Pin y-miyazaki/config actions and workflows to SHA refs (no @vX.Y.Z), and the
#   REPO_REF commit that install.sh downloads from.
#
# Usage:
#   bash scripts/self/ci/pin_config_actions.sh [TAG] [--dry-run] [--no-push]
#   bash scripts/self/ci/pin_config_actions.sh --pin-only [TAG] [--dry-run]
#
# Design Rules:
#   - fix commit → BASE_SHA; tag comes last
#   - Before pinning, a pushing run rebases onto origin/<branch> (pins embed SHAs)
#   - Step 4 aligns pins to RELEASE_SHA for zizmor ref-version-mismatch
#   - --pin-only moves every pin to HEAD in one commit; it never tags or pushes
#   - Tag stays on the release commit; the align commit updates yaml
#
# Output:
#   Git commits, annotated tag, and optional push to origin
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# Global variables
#######################################
DRY_RUN=false
FORCE_TAG=false
GIT_RETRY_ATTEMPTS=3
GIT_RETRY_DELAY="${GIT_RETRY_DELAY:-1}"
NO_PUSH=false
PIN_ONLY=false
REPO_ROOT=""
TAG=""

#######################################
# show_usage: Display script usage
#
# Description:
#   Prints usage information and exits successfully.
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
#
#######################################
function show_usage {
    cat << EOF
Usage: $(basename "$0") [TAG] [--dry-run] [--force-tag] [--no-push] [--pin-only]

Pin y-miyazaki/config actions/workflows to SHA refs (no @vX.Y.Z refs).

Options:
  -h, --help     Display this help message
  --dry-run      Print planned steps without committing, tagging, or pushing
  --force-tag    Overwrite TAG on origin when it already exists (default: refuse)
  --no-push      Commit and tag locally without pushing to origin
  --pin-only     Pin every ref to HEAD in one commit; no tag, no push (TAG defaults to the latest tag)

Examples:
  bash scripts/self/ci/pin_config_actions.sh
  bash scripts/self/ci/pin_config_actions.sh v1.8.14
  bash scripts/self/ci/pin_config_actions.sh --dry-run
  bash scripts/self/ci/pin_config_actions.sh --no-push
  bash scripts/self/ci/pin_config_actions.sh --pin-only
EOF
    exit 0
}

#######################################
# parse_arguments: Parse CLI options
#
# Description:
#   Supports TAG, --dry-run, --no-push, --pin-only, and --help.
#
# Globals:
#   DRY_RUN - Set to true when --dry-run is passed
#   NO_PUSH - Set to true when --no-push is passed
#   PIN_ONLY - Set to true when --pin-only is passed
#   TAG     - Optional release tag (for example v1.8.14)
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   None
#
# Returns:
#   Exits 1 on unknown options or duplicate TAG
#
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
            --force-tag)
                FORCE_TAG=true
                shift
                ;;
            --pin-only)
                PIN_ONLY=true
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
# all_yaml_files: List workflow and action YAML files
#
# Description:
#   Finds *.yml and *.yaml under .github/workflows and .github/actions.
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Sorted file paths, one per line
#
# Returns:
#   None
#
#######################################
function all_yaml_files {
    find . \
        \( -path './.git' -o -path './apm_modules' -o -path './node_modules' \) -prune \
        -o \( -path './.github/workflows/*' -o -path './.github/actions/*' \) \
        \( -name '*.yml' -o -name '*.yaml' \) -type f -print | sort
    # install.sh carries its own pin (REPO_REF), managed together with the YAML pins
    [[ -f install.sh ]] && echo ./install.sh
    return 0
}

#######################################
# apply_pin_sha: Replace config action pins in YAML files and install.sh
#
# Description:
#   Rewrites y-miyazaki/config refs and the install.sh REPO_REF to the given SHA and tag comment.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Full commit SHA to pin
#   $2 - Tag comment (for example v1.8.14)
#   $3+ - YAML file paths
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
function apply_pin_sha {
    local sha="$1"
    local tag="$2"
    local file

    shift 2
    for file in "$@"; do
        [[ -f ${file} ]] || continue
        grep -q -e 'y-miyazaki/config/' -e 'REPO_REF=' "${file}" || continue
        SHA="${sha}" TAG="${tag}" perl -pi -e \
            's/y-miyazaki\/config\/(.+?)\@(?:[a-fA-F0-9]+|v[0-9.]+) # v[0-9.]+/y-miyazaki\/config\/$1\@$ENV{SHA} # $ENV{TAG}/g;
             s/^(readonly REPO_REF=")[a-fA-F0-9]+(" # )v[0-9.]+/$1$ENV{SHA}$2$ENV{TAG}/' \
            "${file}"
    done
}

#######################################
# commit_yaml: Commit changed YAML files
#
# Description:
#   Stages modified YAML files and creates a commit when not in dry-run mode.
#
# Globals:
#   DRY_RUN - Skips git operations when true
#
# Arguments:
#   $1 - Commit message
#
# Outputs:
#   Progress messages to stderr
#
# Returns:
#   0 on success; 1 when there are no YAML changes; 2 when git add/commit fails
#
#######################################
function commit_yaml {
    local message="$1"
    local -a dirty=()
    local -a targets=()
    local f

    if [[ ${DRY_RUN} == true ]]; then
        echo "[dry-run] commit: ${message}" >&2
        return 0
    fi

    # Stage only the files this script manages, not unrelated YAML edits in the tree
    mapfile -t targets < <(all_yaml_files)
    [[ ${#targets[@]} -gt 0 ]] || return 1
    while IFS= read -r f; do
        dirty+=("${f}")
    done < <(git diff --name-only HEAD -- "${targets[@]}")
    [[ ${#dirty[@]} -gt 0 ]] || return 1

    git add -- "${dirty[@]}" || return 2
    retry_git commit --no-verify -m "${message}" -- "${dirty[@]}" || return 2
    echo "committed: ${message}" >&2
}

#######################################
# commit_yaml_or_skip: Commit YAML changes, tolerating only "no changes"
#
# Description:
#   Wraps commit_yaml so a failed git commit aborts the run instead of being
#   treated like an empty diff (which would let the script push stale pins).
#
# Globals:
#   None
#
# Arguments:
#   $1 - Commit message
#
# Outputs:
#   Error message to stderr on failure
#
# Returns:
#   0 when committed or nothing to commit; exits 1 when git fails
#
#######################################
function commit_yaml_or_skip {
    local rc=0

    commit_yaml "$1" || rc=$?
    if [[ ${rc} -gt 1 ]]; then
        echo "git commit failed: $1" >&2
        exit 1
    fi
    return 0
}

#######################################
# next_patch_tag: Compute the next patch release tag
#
# Description:
#   Increments the latest vMAJOR.MINOR.PATCH tag or returns v0.0.1.
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Next tag on stdout (for example v1.2.4)
#
# Returns:
#   None
#
#######################################
function next_patch_tag {
    local latest
    local major minor patch

    latest="$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' | sort -V | tail -1)"
    if [[ -z ${latest} ]]; then
        echo "v0.0.1"
        return 0
    fi

    latest="${latest#v}"
    IFS='.' read -r major minor patch <<< "${latest}"
    echo "v${major}.${minor}.$((patch + 1))"
}

#######################################
# latest_tag: Print the latest vMAJOR.MINOR.PATCH tag
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Latest tag on stdout (empty when none exists)
#
# Returns:
#   0 always
#
#######################################
function latest_tag {
    git tag -l 'v[0-9]*.[0-9]*.[0-9]*' | sort -V | tail -1
}

#######################################
# pin_all_to_head: Pin all config refs to HEAD
#
# Description:
#   Updates every matching YAML pin to the current HEAD SHA and commits.
#
# Globals:
#   DRY_RUN - Skips file updates when true
#   TAG     - Tag comment written beside each pin
#
# Arguments:
#   $1 - Commit message label
#
# Outputs:
#   Progress messages to stderr
#
# Returns:
#   None
#
#######################################
function pin_all_to_head {
    local label="$1"
    local sha
    local -a files=()

    sha="$(git rev-parse HEAD)"
    echo "=== ${label}: all pins → ${sha:0:7} # ${TAG} ===" >&2
    if [[ ${DRY_RUN} == true ]]; then
        echo "[dry-run] pin all to ${sha}" >&2
        return 0
    fi

    mapfile -t files < <(all_yaml_files)
    apply_pin_sha "${sha}" "${TAG}" "${files[@]}"
    commit_yaml_or_skip "chore: ${label} ${TAG} (${sha:0:7})"
}

#######################################
# rebase_onto_origin: Replay local commits onto the current branch's origin tip
#
# Description:
#   Pins embed commit SHAs, so a rebase after pinning would invalidate them and a
#   push rejected as non-fast-forward cannot be repaired. Rebase before pinning.
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Progress to stdout; failure reason to stderr
#
# Returns:
#   0 when rebased or nothing to do; 1 when the rebase failed (it is aborted)
#
#######################################
function rebase_onto_origin {
    local attempt=1
    local branch

    branch="$(git rev-parse --abbrev-ref HEAD 2> /dev/null || true)"
    [[ -n ${branch} && ${branch} != "HEAD" ]] || return 0
    git rev-parse --verify --quiet "refs/remotes/origin/${branch}" > /dev/null || return 0

    echo "=== rebase onto origin/${branch} ==="
    # A failed rebase is aborted before each retry: it covers transient object-read errors
    # right after fetch, while a real conflict fails the same way every time
    while ! git rebase --autostash "origin/${branch}"; do
        git rebase --abort 2> /dev/null || true
        if [[ ${attempt} -ge ${GIT_RETRY_ATTEMPTS} ]]; then
            echo "git rebase origin/${branch} failed; resolve it and re-run" >&2
            return 1
        fi
        echo "git rebase failed (attempt ${attempt}/${GIT_RETRY_ATTEMPTS}); retrying" >&2
        attempt=$((attempt + 1))
        sleep "${GIT_RETRY_DELAY}"
    done
}

#######################################
# retry_git: Run a git command, retrying transient failures
#
# Description:
#   Bind-mounted checkouts can fail ref updates with "nonexistent object"
#   right after the object is written; the object is visible a moment later.
#   Retries the command so that race does not abort a release.
#
# Globals:
#   GIT_RETRY_ATTEMPTS - Maximum attempts
#   GIT_RETRY_DELAY    - Seconds to wait between attempts
#
# Arguments:
#   $@ - git subcommand and arguments
#
# Outputs:
#   Retry notices to stderr
#
# Returns:
#   0 on success; the last exit status after all attempts fail
#
#######################################
function retry_git {
    local attempt=1
    local rc=0

    while true; do
        rc=0
        git "$@" || rc=$?
        [[ ${rc} -eq 0 ]] && return 0
        if [[ ${attempt} -ge ${GIT_RETRY_ATTEMPTS} ]]; then
            return "${rc}"
        fi
        echo "git $1 failed (attempt ${attempt}/${GIT_RETRY_ATTEMPTS}); retrying" >&2
        attempt=$((attempt + 1))
        sleep "${GIT_RETRY_DELAY}"
    done
}

#######################################
# main: Run the pin-and-tag release workflow
#
# Description:
#   Pins config actions through four commit steps, tags RELEASE_SHA, and pushes.
#   With --pin-only, pins every ref to HEAD in one commit and stops.
#
# Globals:
#   DRY_RUN - Skips mutating git operations when true
#   NO_PUSH - Skips git push when true
#   PIN_ONLY - Pins to HEAD only: no tag, no push
#   REPO_ROOT - Repository root directory
#   TAG - Release tag to apply and create
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   Progress and summary to stdout/stderr
#
# Returns:
#   Exits 1 when the repository cannot be resolved
#
#######################################
function main {
    local base_sha=""
    local release_sha=""
    local -a all_files=()
    local -a files=()

    parse_arguments "$@"

    REPO_ROOT="${REPO_ROOT:-$(git rev-parse --show-toplevel 2> /dev/null || true)}"
    if [[ -z ${REPO_ROOT} || ! -e ${REPO_ROOT}/.git ]]; then
        echo "Repository not found" >&2
        exit 1
    fi
    cd "${REPO_ROOT}"

    local pushing=false
    [[ ${PIN_ONLY} != true && ${DRY_RUN} != true && ${NO_PUSH} != true ]] && pushing=true

    if ! git fetch --tags origin 2> /dev/null; then
        # A stale origin ref makes the rebase and the push below fail after pins exist
        if [[ ${pushing} == true ]] && git remote get-url origin > /dev/null 2>&1; then
            echo "git fetch origin failed; refusing to release from a stale origin ref" >&2
            exit 1
        fi
    fi

    if [[ ${pushing} == true ]]; then
        rebase_onto_origin || exit 1
    fi

    if [[ -z ${TAG} && ${PIN_ONLY} == true ]]; then
        TAG="$(latest_tag)"
        [[ -n ${TAG} ]] || TAG="$(next_patch_tag)"
    elif [[ -z ${TAG} ]]; then
        TAG="$(next_patch_tag)"
    fi
    base_sha="$(git rev-parse HEAD)"

    echo "tag:      ${TAG}"
    echo "base_sha: ${base_sha}"
    echo "mode:     SHA only (no @vX.Y.Z refs)"
    echo

    mapfile -t all_files < <(all_yaml_files)

    if [[ ${PIN_ONLY} == true ]]; then
        echo "=== pin only: all pins → HEAD ${base_sha:0:7} # ${TAG} (no tag, no push) ==="
        if [[ ${DRY_RUN} == true ]]; then
            echo "[dry-run]"
        else
            apply_pin_sha "${base_sha}" "${TAG}" "${all_files[@]}"
            commit_yaml_or_skip "chore: pin all to ${base_sha:0:7} (${TAG})"
        fi
        echo
        echo "Done."
        echo "  pinned_sha: ${base_sha}"
        return 0
    fi

    echo "=== 1: all pins → base SHA ${base_sha:0:7} ==="
    if [[ ${DRY_RUN} == true ]]; then
        echo "[dry-run]"
    else
        apply_pin_sha "${base_sha}" "${TAG}" "${all_files[@]}"
        commit_yaml_or_skip "chore: pin all to ${TAG} (${base_sha:0:7})"
    fi

    pin_all_to_head "pin all to release"
    pin_all_to_head "finalize all pins"

    release_sha="$(git rev-parse HEAD)"
    echo "=== 4: align pins to tag target ${release_sha:0:7} # ${TAG} ==="
    if [[ ${DRY_RUN} == true ]]; then
        echo "[dry-run]"
    else
        mapfile -t files < <(all_yaml_files)
        apply_pin_sha "${release_sha}" "${TAG}" "${files[@]}"
        commit_yaml_or_skip "chore: align pins to ${TAG} (${release_sha:0:7})"
    fi

    echo "=== tag ${TAG} @ ${release_sha:0:7} ==="
    # Fail before pushing anything when the tag already exists on origin and overwrite was not requested
    if [[ ${DRY_RUN} != true && ${NO_PUSH} != true && ${FORCE_TAG} != true ]] \
        && git ls-remote --exit-code --tags origin "refs/tags/${TAG}" > /dev/null 2>&1; then
        echo "Tag ${TAG} already exists on origin. Re-run with --force-tag to overwrite." >&2
        exit 1
    fi
    if [[ ${DRY_RUN} != true ]]; then
        retry_git tag -a -f -m "${TAG}" "${TAG}" "${release_sha}"
        if [[ ${NO_PUSH} != true ]]; then
            git push origin HEAD
            if [[ ${FORCE_TAG} == true ]]; then
                git push --force origin "${TAG}"
            else
                git push origin "${TAG}" || {
                    echo "Failed to push ${TAG} (already exists on origin?). Re-run with --force-tag to overwrite." >&2
                    exit 1
                }
            fi
        fi
    fi

    echo
    echo "Done."
    echo "  release_sha: ${release_sha}"
    echo "  tag_target:  ${release_sha} (${TAG})"
    echo "  yaml pins:   y-miyazaki/config/...@${release_sha} # ${TAG}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
