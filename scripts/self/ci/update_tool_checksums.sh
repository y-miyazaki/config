#!/bin/bash
#######################################
# Description:
#   Update tool versions and SHA-256 checksums in reusable workflow inputs.
#   For every `<tool>_checksum` input that carries a `# To get checksum: curl ... "<URL>"`
#   comment, pick the newest stable GitHub release published at least N days ago,
#   download its asset, and rewrite the checksum default, the URL comment, and the
#   matching `<tool>_version` default together.
#
# Usage:
#   bash scripts/self/ci/update_tool_checksums.sh [--dry-run] [--min-age-days N] [FILE...]
#
# Design Rules:
#   - Default target is .github/workflows/*.yaml under the repository root; FILE paths resolve against the current directory
#   - A release is eligible only when published_at is at least --min-age-days (default 7) old; drafts and prereleases never are
#   - Version, checksum, and URL comment of one tool change together or not at all
#   - The asset URL is the comment URL with the current version replaced by the new one; {version} in the asset name
#     stands for the version without v (Renovate rewrites only the tag, so a literal there would go stale)
#   - Renovate updates the same pins (renovate/github-actions-tool-version.json); this script is the manual path
#   - A tool whose comment URL is not a GitHub release asset is reported and skipped
#   - Any failed lookup or download exits non-zero after the remaining tools are processed
#   - UPDATE_TOOL_CHECKSUMS_NOW (epoch seconds) overrides the current time for tests
#
# Output:
#   One line per tool (updated, current, or failed) on stdout; edits workflow files in place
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
FAILED=0
FILES=()
MIN_AGE_DAYS=7
declare -A HASH_CACHE=()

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
Usage: $(basename "$0") [--dry-run] [--min-age-days N] [FILE...]

Update tool versions and SHA-256 checksums of reusable workflow inputs together.
Only GitHub releases published at least N days ago (default 7) are adopted.

Options:
  -h, --help          Display this help message
  --dry-run           Print the planned updates without downloading or editing
  --min-age-days N    Minimum release age in days (default: 7)

Arguments:
  FILE                Workflow files to update (default: .github/workflows/*.yaml in the repository root)

Examples:
  bash scripts/self/ci/update_tool_checksums.sh
  bash scripts/self/ci/update_tool_checksums.sh --dry-run
  bash scripts/self/ci/update_tool_checksums.sh --min-age-days 14 .github/workflows/ci-shell-script.yaml
EOF
    exit 0
}

#######################################
# parse_arguments: Parse command line options and FILE arguments
#
# Globals:
#   DRY_RUN, FILES, MIN_AGE_DAYS
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   None (errors to stderr)
#
# Returns:
#   0 on success; exits non-zero on an unknown option or a bad value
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
                [[ $# -ge 2 ]] || error_exit "--min-age-days requires a value"
                [[ $2 =~ ^[0-9]+$ ]] || error_exit "--min-age-days must be a non-negative integer: $2"
                MIN_AGE_DAYS="$2"
                shift 2
                ;;
            -*)
                error_exit "unknown option: $1"
                ;;
            *)
                [[ -f $1 ]] || error_exit "file not found: $1"
                FILES+=("$1")
                shift
                ;;
        esac
    done
}

#######################################
# asset_sha256: Store the SHA-256 of a downloaded URL in HASH_CACHE (one download per URL)
#
# Globals:
#   HASH_CACHE - written (call without command substitution so the cache survives)
#
# Arguments:
#   $1 - Asset URL
#
# Outputs:
#   None
#
# Returns:
#   Non-zero when the download fails
#
#######################################
function asset_sha256 {
    local url="$1" digest
    if [[ -z ${HASH_CACHE[${url}]:-} ]]; then
        digest=$(curl -fsSL --retry 3 "${url}" | sha256sum) || return 1
        HASH_CACHE[${url}]="${digest%% *}"
    fi
}

#######################################
# error_exit: Print an error and exit non-zero
#
# Globals:
#   None
#
# Arguments:
#   $1 - Error message
#
# Outputs:
#   Message to stderr
#
# Returns:
#   Exits 1
#
#######################################
function error_exit {
    echo "Error: $1" >&2
    exit 1
}

#######################################
# latest_eligible_tag: Newest stable release tag old enough to adopt
#
# Globals:
#   MIN_AGE_DAYS, UPDATE_TOOL_CHECKSUMS_NOW
#
# Arguments:
#   $1 - owner/repo
#
# Outputs:
#   Tag name to stdout (empty when none is eligible)
#
# Returns:
#   Non-zero when the release list cannot be read
#
#######################################
function latest_eligible_tag {
    local repo="$1" now cutoff releases
    now="${UPDATE_TOOL_CHECKSUMS_NOW:-$(date +%s)}"
    cutoff=$((now - MIN_AGE_DAYS * 86400))
    releases=$(gh api "repos/${repo}/releases?per_page=100") || return 1
    jq -r --argjson cutoff "${cutoff}" '
        .[] | select(.draft == false and .prerelease == false and .published_at != null)
        | select(.tag_name | test("^v?[0-9]+(\\.[0-9]+)*$"))
        | select((.published_at | fromdateiso8601) <= $cutoff) | .tag_name
    ' <<< "${releases}" | sed 's/^v//' | sort -V | tail -n 1
}

#######################################
# list_tools: Print one tab-separated record per tool of a workflow file
#
# Description:
#   Record: name, checksum line, comment line, version line, all 1-based line numbers.
#   A tool is listed only when its checksum default, its "To get checksum" comment,
#   and its version default are all present.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Workflow file
#
# Outputs:
#   Records to stdout
#
# Returns:
#   0 on success
#
#######################################
function list_tools {
    awk '
        /^      [a-z0-9_]+_checksum:[[:space:]]*$/ {
            name = $1; sub(/_checksum:$/, "", name); cur = name; kind = "ck"; next
        }
        /^      [a-z0-9_]+_version:[[:space:]]*$/ {
            name = $1; sub(/_version:$/, "", name); cur = name; kind = "ver"; next
        }
        /^      [A-Za-z0-9_]+:[[:space:]]*$/ { cur = ""; next }
        cur != "" && kind == "ck" && /^        default:/ { ck[cur] = NR; next }
        cur != "" && kind == "ck" && /^        # To get checksum:/ { cm[cur] = NR; next }
        cur != "" && kind == "ver" && /^        default:/ { ver[cur] = NR; next }
        END {
            for (n in ck) if ((n in cm) && (n in ver)) printf "%s\t%d\t%d\t%d\n", n, ck[n], cm[n], ver[n]
        }
    ' "$1" | sort
}

#######################################
# replace_in_line: Replace a literal string inside one line of a file
#
# Description:
#   Pure bash substitution, so characters special to sed (| & \\ [ *) in either value are safe.
#
# Globals:
#   None
#
# Arguments:
#   $1 - File
#   $2 - 1-based line number
#   $3 - Literal text to replace
#   $4 - Replacement text
#
# Outputs:
#   None (rewrites the file in place)
#
# Returns:
#   0 on success; 1 when the line does not contain the text
#
#######################################
function replace_in_line {
    local file="$1" line="$2" old="$3" new="$4"
    local lines=()
    mapfile -t lines < "${file}"
    [[ ${lines[line - 1]} == *"${old}"* ]] || return 1
    lines[line - 1]="${lines[line - 1]/"${old}"/"${new}"}"
    printf '%s\n' "${lines[@]}" > "${file}"
}

#######################################
# require_tools: Fail fast when a required command is missing
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Returns:
#   0 when every tool exists; exits 1 otherwise
#
#######################################
function require_tools {
    local tool
    for tool in awk curl date gh git jq sed sha256sum sort; do
        command -v "${tool}" > /dev/null 2>&1 || error_exit "required command not found: ${tool}"
    done
}

#######################################
# update_tool: Update one tool of one file
#
# Globals:
#   DRY_RUN, FAILED
#
# Arguments:
#   $1 - File
#   $2 - Tool name
#   $3 - Checksum default line number
#   $4 - "To get checksum" comment line number
#   $5 - Version default line number
#
# Outputs:
#   Result line to stdout (failures to stderr)
#
# Returns:
#   0 always; a failure sets FAILED=1 so the run continues with the remaining tools
#
#######################################
function update_tool {
    local file="$1" name="$2" ck_line="$3" cm_line="$4" ver_line="$5"
    local comment url repo cur_raw prefix cur new new_url asset_url digest old_hash

    comment=$(sed -n "${cm_line}p" "${file}")
    url=$(sed -n 's/.*curl[^"]*"\([^"]*\)".*/\1/p' <<< "${comment}")
    if [[ ! ${url} =~ ^https://github\.com/([^/]+/[^/]+)/releases/download/ ]]; then
        echo "skipped ${file}: ${name} (comment URL is not a GitHub release asset)"
        return 0
    fi
    repo="${BASH_REMATCH[1]}"

    cur_raw=$(sed -n "${ver_line}p" "${file}" | sed -n 's/.*default:[[:space:]]*"\([^"]*\)".*/\1/p')
    [[ -n ${cur_raw} ]] || {
        echo "failed ${file}: ${name} (version default not found)" >&2
        FAILED=1
        return 0
    }
    prefix=""
    [[ ${cur_raw} == v* ]] && prefix="v"
    cur="${cur_raw#v}"

    if ! new=$(latest_eligible_tag "${repo}"); then
        echo "failed ${file}: ${name} (cannot list releases of ${repo})" >&2
        FAILED=1
        return 0
    fi
    if [[ -z ${new} || ${new} == "${cur}" || $(printf '%s\n%s\n' "${cur}" "${new}" | sort -V | tail -n 1) == "${cur}" ]]; then
        echo "current ${file}: ${name} ${cur_raw}"
        return 0
    fi

    new_url="${url//"${cur}"/"${new}"}"
    if [[ ${new_url} == "${url}" ]]; then
        echo "failed ${file}: ${name} (comment URL does not contain version ${cur})" >&2
        FAILED=1
        return 0
    fi
    if [[ ${DRY_RUN} == true ]]; then
        echo "would update ${file}: ${name} ${cur_raw} -> ${prefix}${new}"
        return 0
    fi
    old_hash=$(sed -n "${ck_line}p" "${file}" | sed -n 's/.*"\([0-9a-fA-F]\{64\}\)".*/\1/p')
    if [[ -z ${old_hash} ]]; then
        echo "failed ${file}: ${name} (checksum default is not a 64-hex value)" >&2
        FAILED=1
        return 0
    fi
    digest=""
    asset_url="${new_url//\{version\}/${new}}"
    if asset_sha256 "${asset_url}"; then
        digest="${HASH_CACHE[${asset_url}]}"
    fi
    if [[ ! ${digest} =~ ^[0-9a-f]{64}$ ]]; then
        echo "failed ${file}: ${name} (cannot download ${asset_url})" >&2
        FAILED=1
        return 0
    fi

    if ! {
        replace_in_line "${file}" "${ck_line}" "${old_hash}" "${digest}" \
            && replace_in_line "${file}" "${cm_line}" "${url}" "${new_url}" \
            && replace_in_line "${file}" "${ver_line}" "\"${cur_raw}\"" "\"${prefix}${new}\""
    }; then
        echo "failed ${file}: ${name} (could not rewrite lines ${ck_line}, ${cm_line}, ${ver_line})" >&2
        FAILED=1
        return 0
    fi
    echo "updated ${file}: ${name} ${cur_raw} -> ${prefix}${new}"
}

#######################################
# main: Entry point
#
# Globals:
#   FAILED, FILES
#
# Arguments:
#   $@ - Command line arguments
#
# Returns:
#   0 when every tool was processed; 1 when any lookup or download failed
#
#######################################
function main {
    local file name ck_line cm_line ver_line repo_root
    parse_arguments "$@"
    require_tools

    if [[ ${#FILES[@]} -eq 0 ]]; then
        repo_root=$(git rev-parse --show-toplevel) || error_exit "cannot determine the repository root"
        shopt -s nullglob
        FILES=("${repo_root}"/.github/workflows/*.yaml)
        shopt -u nullglob
        [[ ${#FILES[@]} -gt 0 ]] || error_exit "no workflow files under ${repo_root}/.github/workflows"
    fi

    for file in "${FILES[@]}"; do
        while IFS=$'\t' read -r name ck_line cm_line ver_line; do
            [[ -n ${name} ]] || continue
            update_tool "${file}" "${name}" "${ck_line}" "${cm_line}" "${ver_line}"
        done < <(list_tools "${file}")
    done

    exit "${FAILED}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
