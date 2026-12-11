#!/bin/bash
#######################################
# Description:
#   Update pinned Claude Code plugin marketplaces in a plugin list file to the newest stable
#   release tag that is old enough, and rewrite the pin to that tag's commit SHA.
#
# Usage:
#   bash run.sh [--dry-run] [--min-age-days N] FILE...
#
# Design Rules:
#   - Only lines of the form "marketplace owner/repo#<40-hex commit SHA> # <tag>" are read and rewritten;
#     other lines (comments, unpinned or branch-pinned marketplaces, plugin lines, other sources) stay unchanged
#   - Tags come from the GitHub API of the marketplace repository; only stable tags "vX.Y.Z" or "X.Y.Z"
#     (no pre-release suffix) count
#   - Only the newest 100 tags (first API page) are inspected
#   - A tag is adopted only when its commit is at least --min-age-days old (default 7, matching Renovate
#     minimumReleaseAge); the committer date stands in for the publish date because a tag has none, so the
#     check is advisory: an upstream that backdates a commit is not detected
#   - GITHUB_API_URL (default api.github.com) must serve the marketplace repositories; the optional token is sent to it
#   - A pin is never downgraded: a tag older than or equal to the current one is up to date
#   - Lookup failures keep the pin and make the script exit 2 after the other updates;
#     other errors (bad option, missing file or tool) exit 1
#
# Output:
#   One line per pinned marketplace on stdout ("FILE: owner/repo OLD -> NEW", "FILE: owner/repo OLD (up to date)")
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# Global variables
#######################################
# Overridable for tests; GH_TOKEN (optional) raises the API rate limit
GITHUB_API_URL="${GITHUB_API_URL:-https://api.github.com}"
DRY_RUN=false
FILES=()
# Minimum days since a tag's commit before it is adopted (0 disables the filter)
MIN_AGE_DAYS=7
# Current time in epoch seconds; overridable for tests
NOW_EPOCH="${NOW_EPOCH:-$(date +%s)}"

#######################################
# show_usage: Display script usage
#
# Description:
#   Prints usage information and exits successfully.
#
# Globals:
#   MIN_AGE_DAYS - Shown as the default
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
Usage: $(basename "$0") [--dry-run] [--min-age-days N] FILE...

Update pinned Claude Code plugin marketplaces ("marketplace owner/repo#<SHA> # <tag>")
to the newest stable tag that is old enough and pin its commit SHA.

Arguments:
  FILE                Plugin list file to update (at least one)

Options:
  -h, --help          Display this help message
  --dry-run           Report updates without rewriting files
  --min-age-days N    Skip tags whose commit is younger than N days (default: ${MIN_AGE_DAYS}; 0 disables)

Examples:
  bash run.sh --dry-run env/common/claude_plugins.txt
  bash run.sh --min-age-days 0 env/common/claude_plugins.txt
EOF
    exit 0
}

#######################################
# parse_arguments: Parse CLI options
#
# Description:
#   Supports --dry-run, --min-age-days, --help, and positional FILE arguments.
#
# Globals:
#   DRY_RUN      - Set to true when --dry-run is passed
#   FILES        - Appended with positional arguments
#   MIN_AGE_DAYS - Set from --min-age-days
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   Error messages to stderr
#
# Returns:
#   Exits 1 on unknown options or an invalid --min-age-days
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
            --min-age-days)
                if [[ $# -lt 2 || ! $2 =~ ^[0-9]+$ ]]; then
                    echo "--min-age-days needs a non-negative integer" >&2
                    exit 1
                fi
                MIN_AGE_DAYS="$2"
                shift 2
                ;;
            -*)
                echo "Unknown option: $1" >&2
                exit 1
                ;;
            *)
                FILES+=("$1")
                shift
                ;;
        esac
    done
}

#######################################
# api_get: GET a GitHub API path
#
# Description:
#   Sends the request with the token when GH_TOKEN is set and prints the body.
#
# Globals:
#   GITHUB_API_URL - API base URL
#   GH_TOKEN       - Optional token
#
# Arguments:
#   $1 - API path starting with /
#
# Outputs:
#   Response body to stdout
#
# Returns:
#   curl exit status
#
#######################################
function api_get {
    local -a args=(--fail --silent --show-error --max-time 30 -H "Accept: application/vnd.github+json")
    [[ -z ${GH_TOKEN:-} ]] || args+=(-H "Authorization: Bearer ${GH_TOKEN}")
    curl "${args[@]}" "${GITHUB_API_URL}$1"
}

#######################################
# latest_allowed_tag: Find the newest stable tag whose commit is old enough
#
# Description:
#   Lists the tags of a repository, sorts the stable ones by version, and returns the first whose
#   commit date is at least MIN_AGE_DAYS old as "TAG SHA".
#
# Globals:
#   MIN_AGE_DAYS - Minimum age in days
#   NOW_EPOCH    - Current time in epoch seconds
#
# Arguments:
#   $1 - owner/repo
#
# Outputs:
#   "TAG SHA" to stdout
#
# Returns:
#   0 when a tag is found; 1 when none is allowed or a request failed
#
#######################################
function latest_allowed_tag {
    local repo="$1"
    local tags body tag sha date epoch

    tags="$(api_get "/repos/${repo}/tags?per_page=100")" || return 1
    while read -r tag sha; do
        [[ -n ${tag} ]] || continue
        body="$(api_get "/repos/${repo}/commits/${sha}")" || return 1
        date="$(jq -r '.commit.committer.date // empty' <<< "${body}")"
        [[ -n ${date} ]] || continue
        epoch="$(date -d "${date}" +%s)" || continue
        if ((NOW_EPOCH - epoch >= MIN_AGE_DAYS * 86400)); then
            echo "${tag} ${sha}"
            return 0
        fi
    done < <(jq -r '.[] | select(.name | test("^v?[0-9]+\\.[0-9]+\\.[0-9]+$")) | "\(.name | ltrimstr("v")) \(.name) \(.commit.sha)"' <<< "${tags}" | sort -rV -k1,1 | cut -d' ' -f2-)
    return 1
}

#######################################
# main: Update pinned marketplaces in every file
#
# Description:
#   Rewrites each pinned marketplace line to the newest allowed tag and prints each result.
#
# Globals:
#   DRY_RUN      - Skips rewriting when true
#   FILES        - Target files
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   Results to stdout; errors to stderr
#
# Returns:
#   0 on success; 2 when a lookup failed (other pins are still updated); exits 1 on other errors
#
#######################################
function main {
    local cmd file i line repo old_sha old_tag found new_tag new_sha changed
    local failed=0
    local -a lines

    parse_arguments "$@"
    for cmd in curl jq; do
        if ! command -v "${cmd}" > /dev/null 2>&1; then
            echo "Required command not found: ${cmd}" >&2
            exit 1
        fi
    done
    if [[ ${#FILES[@]} -eq 0 ]]; then
        echo "At least one FILE is required" >&2
        exit 1
    fi

    for file in "${FILES[@]}"; do
        if [[ ! -f ${file} ]]; then
            echo "File not found: ${file}" >&2
            exit 1
        fi
        mapfile -t lines < "${file}"
        changed=false
        for i in "${!lines[@]}"; do
            line="${lines[${i}]}"
            [[ ${line} =~ ^marketplace[[:space:]]+([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)\#([0-9a-f]{40})[[:space:]]+\#[[:space:]]*([^[:space:]]+)[[:space:]]*$ ]] || continue
            repo="${BASH_REMATCH[1]}"
            old_sha="${BASH_REMATCH[2]}"
            old_tag="${BASH_REMATCH[3]}"
            if ! found="$(latest_allowed_tag "${repo}")"; then
                echo "${file}: ${repo} ${old_tag} (no allowed stable tag found or lookup failed; unchanged)" >&2
                failed=1
                continue
            fi
            new_tag="${found% *}"
            new_sha="${found#* }"
            if [[ ${new_sha} == "${old_sha}" || "$(printf '%s\n%s\n' "${old_tag#v}" "${new_tag#v}" | sort -V | tail -1)" == "${old_tag#v}" ]]; then
                echo "${file}: ${repo} ${old_tag} (up to date)"
                continue
            fi
            echo "${file}: ${repo} ${old_tag} -> ${new_tag}"
            lines[i]="marketplace ${repo}#${new_sha} # ${new_tag}"
            changed=true
        done
        if [[ ${changed} == true && ${DRY_RUN} != true ]]; then
            printf '%s\n' "${lines[@]}" > "${file}"
        fi
    done

    [[ ${failed} -eq 0 ]] || return 2
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
