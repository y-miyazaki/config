#!/bin/bash
#######################################
# Description:
#   Update pinned VS Code extension versions ("publisher.name@x.y.z") in
#   devcontainer.json files to the latest stable release from the Visual Studio Marketplace
#   (VS Code) or Open VSX (Cursor).
#
# Usage:
#   bash run.sh [--dry-run] [--min-age-days N] [--registry marketplace|openvsx] [--vscode-version X.Y.Z] FILE...
#
# Design Rules:
#   - Only uncommented array entries of the form "publisher.name@version" are read and rewritten;
#     "// ..." lines and unpinned entries stay unchanged
#   - FILE is required (no repository path is assumed); a path resolves against the current directory
#   - --registry picks the registry: marketplace (default, VS Code) or openvsx (Cursor); the two registries
#     publish different versions, so never run one file against both
#   - marketplace: one extensionquery POST covers every pinned ID
#   - openvsx: one versions request per ID, then one detail request per candidate among the newest
#     OPENVSX_CANDIDATES versions (the detail holds the publish date, the pre-release flag and engines.vscode)
#   - Pre-release versions are skipped; with --vscode-version (either registry), versions whose
#     engines.vscode minimum is newer than that VS Code version are skipped too (for openvsx pass
#     the VS Code version Cursor is based on)
#   - Versions published less than --min-age-days ago (default 7, matching Renovate
#     minimumReleaseAge) are skipped; versions without a publish date are skipped too
#   - A pin is never downgraded: a pin newer than every allowed version stays unchanged
#   - Lookup failures leave the pin unchanged and make the script exit 2 after all other updates;
#     other errors (bad option, missing file or tool, failed Marketplace request) exit 1
#
# Output:
#   One line per pinned extension on stdout ("FILE: ID OLD -> NEW", "FILE: ID OLD (up to date)",
#   or "FILE: ID OLD (newer than latest allowed NEW; unchanged)")
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091 # sibling file; resolved at run time from SCRIPT_DIR
source "${SCRIPT_DIR}/pin_versions.sh"
# shellcheck disable=SC1091 # shared library; resolved at run time from SCRIPT_DIR
source "${SCRIPT_DIR}/../../lib/vscode-extensions/check_registry.sh"

#######################################
# Global variables
#######################################
DRY_RUN=false
FILES=()
# Overridable for tests; the public Marketplace endpoint needs no credentials
MARKETPLACE_URL="${MARKETPLACE_URL:-https://marketplace.visualstudio.com/_apis/public/gallery/extensionquery}"
# Number of newest Open VSX versions inspected per extension (the detail request per version is the cost)
# shellcheck disable=SC2034 # read by openvsx_latest_version in pin_versions.sh
OPENVSX_CANDIDATES=20
# Overridable for tests; the public Open VSX API needs no credentials
OPENVSX_URL="${OPENVSX_URL:-https://open-vsx.org/api}"
# Registry to read versions from: marketplace or openvsx
REGISTRY="marketplace"
# Minimum days since a version was published before it is adopted (0 disables the filter)
MIN_AGE_DAYS=7
# Current time in epoch seconds; overridable for tests
NOW_EPOCH="${NOW_EPOCH:-$(date +%s)}"
# VS Code version (X.Y.Z) used to filter engines.vscode; empty disables the filter
VSCODE_VERSION=""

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
Usage: $(basename "$0") [--dry-run] [--min-age-days N] [--registry marketplace|openvsx] [--vscode-version X.Y.Z] FILE...

Update pinned VS Code extensions ("publisher.name@x.y.z") in devcontainer.json
to the latest stable version of the Visual Studio Marketplace or Open VSX.

Arguments:
  FILE                    devcontainer.json or extensions.json to update (at least one)

Options:
  -h, --help              Display this help message
  --dry-run               Report updates without rewriting files
  --min-age-days N        Skip versions published less than N days ago (default: ${MIN_AGE_DAYS}; 0 disables)
  --registry NAME         marketplace (VS Code, default) or openvsx (Cursor)
  --vscode-version X.Y.Z  Skip versions whose engines.vscode needs a newer VS Code
                          (for openvsx: the VS Code version Cursor is based on)

Examples:
  bash run.sh --dry-run .devcontainer/devcontainer.json
  bash run.sh --registry openvsx .devcontainer/cursor/devcontainer.json
  bash run.sh --vscode-version 1.106.0 .devcontainer/devcontainer.json .vscode/extensions.json
  bash run.sh --registry openvsx --vscode-version 1.99.3 .devcontainer/cursor/devcontainer.json
  bash run.sh --min-age-days 0 .devcontainer/devcontainer.json
EOF
    exit 0
}

#######################################
# parse_arguments: Parse CLI options
#
# Description:
#   Supports --dry-run, --min-age-days, --registry, --vscode-version, --help, and positional FILE arguments.
#
# Globals:
#   DRY_RUN        - Set to true when --dry-run is passed
#   FILES          - Appended with positional arguments
#   MIN_AGE_DAYS   - Set from --min-age-days
#   REGISTRY       - Set from --registry
#   VSCODE_VERSION - Set from --vscode-version
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   Error messages to stderr
#
# Returns:
#   Exits 1 on unknown options or an invalid --min-age-days, --registry, or --vscode-version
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
            --registry)
                if [[ $# -lt 2 ]]; then
                    echo "--registry needs marketplace or openvsx" >&2
                    exit 1
                fi
                check_registry "$2" || exit 1
                REGISTRY="$2"
                shift 2
                ;;
            --vscode-version)
                if [[ $# -lt 2 || ! $2 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                    echo "--vscode-version needs X.Y.Z" >&2
                    exit 1
                fi
                # shellcheck disable=SC2034 # read by engine_allows in pin_versions.sh
                VSCODE_VERSION="$2"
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
# main: Update pinned extensions in every target file
#
# Description:
#   Collects pins, looks up the latest versions in the selected registry, prints each
#   result, and rewrites files unless --dry-run is set.
#
# Globals:
#   DRY_RUN                  - Skips rewriting when true
#   FILES                    - Target files
#   REGISTRY                 - Registry to read versions from
#
# Arguments:
#   $@ - Command line arguments
#
# Outputs:
#   Results to stdout; errors to stderr
#
# Returns:
#   0 on success; 2 when a pin could not be resolved (other pins are still updated);
#   exits 1 on missing commands, no FILE, unreadable or invalid files, or a failed query
#
#######################################
function main {
    local cmd file pin id old new key response label
    local failed=0
    local -a ids=()
    local -A latest=()
    local -A seen=()

    parse_arguments "$@"
    label="Marketplace"
    [[ ${REGISTRY} == "openvsx" ]] && label="Open VSX"

    for cmd in curl jq node perl; do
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
        extract_pins "${file}" > /dev/null || exit 1
        while IFS= read -r pin; do
            id="${pin%@*}"
            [[ -n ${seen[${id,,}]:-} ]] && continue
            seen[${id,,}]=1
            ids+=("${id}")
        done < <(extract_pins "${file}")
    done

    if [[ ${#ids[@]} -eq 0 ]]; then
        echo "No pinned extensions found"
        return 0
    fi

    if [[ ${REGISTRY} == "openvsx" ]]; then
        for id in "${ids[@]}"; do
            latest[${id,,}]="$(openvsx_latest_version "${id}" || true)"
        done
    else
        response="$(mktemp)"
        # shellcheck disable=SC2064 # expand now: response is local to main
        trap "rm -f '${response}'" EXIT
        if ! query_marketplace "${response}" "${ids[@]}"; then
            echo "Marketplace query failed: ${MARKETPLACE_URL}" >&2
            exit 1
        fi

        for id in "${ids[@]}"; do
            key="${id,,}"
            latest[${key}]="$(latest_version "${response}" "${id}" || true)"
        done
    fi

    for file in "${FILES[@]}"; do
        while IFS= read -r pin; do
            id="${pin%@*}"
            old="${pin##*@}"
            new="${latest[${id,,}]}"
            if [[ -z ${new} ]]; then
                echo "${file}: ${id} ${old} (no stable ${label} version found; unchanged)" >&2
                failed=1
            elif [[ ${new} == "${old}" ]]; then
                echo "${file}: ${id} ${old} (up to date)"
            elif [[ "$(printf '%s\n%s\n' "${old}" "${new}" | sort -V | tail -1)" == "${old}" ]]; then
                echo "${file}: ${id} ${old} (newer than latest allowed ${new}; unchanged)"
            else
                echo "${file}: ${id} ${old} -> ${new}"
                if [[ ${DRY_RUN} != true ]]; then
                    rewrite_pin "${file}" "${id}" "${old}" "${new}"
                    if ! grep -qF "\"${id}@${new}\"" "${file}"; then
                        echo "${file}: ${id} ${old} (could not rewrite to ${new}; the entry must start its line; unchanged)" >&2
                        failed=1
                    fi
                fi
            fi
        done < <(extract_pins "${file}")
    done

    [[ ${failed} -eq 0 ]] || return 2
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
