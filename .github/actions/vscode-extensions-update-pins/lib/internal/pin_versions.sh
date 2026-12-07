#!/bin/bash
#######################################
# Description:
#   Version-selection and rewrite helpers of the vscode-extensions-update-pins action.
#   Sourced by run.sh; reads MIN_AGE_DAYS, NOW_EPOCH, VSCODE_VERSION, MARKETPLACE_URL,
#   OPENVSX_URL and OPENVSX_CANDIDATES from the caller.
#
# Usage:
#   source "${SCRIPT_DIR}/internal/_init.sh"
#
# Design Rules:
#   - Sourced library: no set -euo, no main; the caller owns secure defaults.
#   - Functions are listed in a-z order.
#######################################
#######################################
# pin_versions_engine_allows: Check an engines.vscode range against a VS Code version
#
# Description:
#   Reads the minimum version from ranges such as "^1.90.0", ">=1.60.0", or "*"
#   and compares it with the given VS Code version. Upper bounds are not evaluated.
#
# Globals:
#   None
#
# Arguments:
#   $1 - engines.vscode value (may be empty)
#   $2 - VS Code version X.Y.Z (empty allows everything)
#
# Outputs:
#   None
#
# Returns:
#   0 when the version is allowed; 1 otherwise
#
#######################################
function pin_versions_engine_allows {
    local engine="$1"
    local vscode="$2"
    local minimum

    [[ -n ${vscode} ]] || return 0
    minimum="$(sed -E 's/^[[:space:]]*[\^~>=]*[[:space:]]*//; s/-.*$//' <<< "${engine}")"
    [[ ${minimum} =~ ^[0-9]+(\.[0-9]+)*$ ]] || return 0
    [[ "$(printf '%s\n%s\n' "${minimum}" "${vscode}" | sort -V | head -1)" == "${minimum}" ]]
}

#######################################
# pin_versions_extract: List pinned extension entries in a file
#
# Description:
#   Prints the "publisher.name@version" entries of customizations.vscode.extensions and
#   recommendations, through the shared reader of the vscode-extensions-* actions
#   (.github/actions/lib/vscode-extensions/list_entries.js); commented-out and unpinned entries are not listed.
#
# Globals:
#   None
#
# Arguments:
#   $1 - devcontainer.json or extensions.json path
#
# Outputs:
#   "publisher.name@version" lines on stdout
#
# Returns:
#   Non-zero when the file cannot be read or holds an unsupported entry
#
#######################################
function pin_versions_extract {
    local reader
    reader="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib/vscode-extensions" && pwd)/list_entries.js"

    node "${reader}" "$1" | { grep -F '@' || true; }
}

#######################################
# pin_versions_latest_version: Pick the newest allowed version from a Marketplace response
#
# Description:
#   Matches the extension ID case-insensitively, drops pre-release versions, versions
#   published within MIN_AGE_DAYS (or without a publish date), and versions rejected by
#   pin_versions_engine_allows, and prints the highest remaining version.
#
# Globals:
#   MIN_AGE_DAYS   - Minimum age in days of an adopted version
#   NOW_EPOCH      - Current time in epoch seconds
#   VSCODE_VERSION - Passed to pin_versions_engine_allows
#
# Arguments:
#   $1 - Marketplace response JSON file
#   $2 - Extension ID (publisher.name)
#
# Outputs:
#   Version on stdout
#
# Returns:
#   0 on success; 1 when the extension or an allowed version is not found
#
#######################################
function pin_versions_latest_version {
    local response="$1"
    local id="$2"
    local version prerelease engine old_enough
    local -a candidates=()

    # \x1f separates fields: tab is IFS whitespace, so read would merge an empty engine field
    while IFS=$'\x1f' read -r version prerelease engine old_enough; do
        [[ ${prerelease} == "true" ]] && continue
        [[ ${old_enough} == "true" ]] || continue
        pin_versions_engine_allows "${engine}" "${VSCODE_VERSION}" || continue
        [[ ${version} =~ ^[A-Za-z0-9.+_-]+$ ]] || continue
        candidates+=("${version}")
    done < <(jq -r --arg id "${id,,}" --argjson cutoff "$((NOW_EPOCH - MIN_AGE_DAYS * 86400))" '
        .results[0].extensions[]?
        | select(((.publisher.publisherName + "." + .extensionName) | ascii_downcase) == $id)
        | .versions[]?
        | (reduce (.properties // [])[] as $p ({}; .[$p.key] = $p.value)) as $props
        | [.version,
           ($props["Microsoft.VisualStudio.Code.PreRelease"] // "false"),
           ($props["Microsoft.VisualStudio.Code.Engine"] // ""),
           ((.lastUpdated // "" | sub("\\.[0-9]+"; "") | try fromdateiso8601 catch null) as $t
            | if $t == null then "false" else ($t <= $cutoff | tostring) end)]
        | join("\u001f")' "${response}")

    [[ ${#candidates[@]} -gt 0 ]] || return 1
    printf '%s\n' "${candidates[@]}" | sort -uV | tail -1
}

#######################################
# pin_versions_openvsx_latest_version: Pick the newest allowed version from Open VSX
#
# Description:
#   Lists the newest OPENVSX_CANDIDATES versions of the extension, reads the detail of each,
#   drops pre-release versions, versions published within MIN_AGE_DAYS (or without a publish
#   date), and versions rejected by pin_versions_engine_allows, and prints the highest remaining version.
#   VSCODE_VERSION must then be the VS Code version Cursor is based on.
#
# Globals:
#   MIN_AGE_DAYS      - Minimum age in days of an adopted version
#   NOW_EPOCH         - Current time in epoch seconds
#   OPENVSX_CANDIDATES - Number of newest versions inspected
#   OPENVSX_URL       - Open VSX API base URL
#   VSCODE_VERSION    - Passed to pin_versions_engine_allows
#
# Arguments:
#   $1 - Extension ID (publisher.name)
#
# Outputs:
#   Version on stdout
#
# Returns:
#   0 on success; 1 when the request fails or no allowed version is found
#
#######################################
function pin_versions_openvsx_latest_version {
    local id="$1"
    local namespace="${id%%.*}"
    local name="${id#*.}"
    local version old_enough engine detail
    local -a candidates=() versions=()

    mapfile -t versions < <(curl -fsS --max-time 60 "${OPENVSX_URL}/${namespace}/${name}/versions?size=${OPENVSX_CANDIDATES}" \
        | jq -r '.versions // {} | keys_unsorted[]')

    for version in "${versions[@]}"; do
        [[ ${version} =~ ^[A-Za-z0-9.+_-]+$ ]] || continue
        detail="$(curl -fsS --max-time 60 "${OPENVSX_URL}/${namespace}/${name}/${version}" \
            | jq -r --argjson cutoff "$((NOW_EPOCH - MIN_AGE_DAYS * 86400))" '
                (if .preRelease == true then "false"
                 else ((.timestamp // "" | sub("\\.[0-9]+"; "") | try fromdateiso8601 catch null) as $t
                     | if $t == null then "false" else ($t <= $cutoff | tostring) end)
                 end) as $ok
                | [$ok, (.engines.vscode? // "" | tostring)]
                | join("\u001f")')" || continue
        IFS=$'\x1f' read -r old_enough engine <<< "${detail}"
        [[ ${old_enough} == "true" ]] || continue
        pin_versions_engine_allows "${engine}" "${VSCODE_VERSION}" || continue
        candidates+=("${version}")
    done

    [[ ${#candidates[@]} -gt 0 ]] || return 1
    printf '%s\n' "${candidates[@]}" | sort -uV | tail -1
}

#######################################
# pin_versions_query_marketplace: Fetch version data for extension IDs
#
# Description:
#   Sends one extensionquery POST (IncludeVersions | IncludeVersionProperties).
#
# Globals:
#   MARKETPLACE_URL - extensionquery endpoint
#
# Arguments:
#   $1  - Output JSON file
#   $2+ - Extension IDs (publisher.name)
#
# Outputs:
#   Response JSON written to $1
#
# Returns:
#   Non-zero when the request fails
#
#######################################
function pin_versions_query_marketplace {
    local out="$1"
    shift

    jq -n '{filters: [{criteria: [$ARGS.positional[] | {filterType: 7, value: .}], pageSize: 1000}], flags: 17}' \
        --args "$@" \
        | curl -fsS --max-time 60 -X POST "${MARKETPLACE_URL}" \
            -H 'Accept: application/json;api-version=3.0-preview.1' \
            -H 'Content-Type: application/json' \
            --data-binary @- -o "${out}"
}

#######################################
# pin_versions_rewrite: Replace one pinned version in a file
#
# Description:
#   Rewrites "ID@OLD" to "ID@NEW" on uncommented array entry lines only.
#
# Globals:
#   None
#
# Arguments:
#   $1 - File path
#   $2 - Extension ID as written in the file
#   $3 - Current version
#   $4 - New version
#
# Outputs:
#   None
#
# Returns:
#   Non-zero when perl fails
#
#######################################
function pin_versions_rewrite {
    ID="$2" OLD="$3" NEW="$4" perl -pi -e \
        's/^(\s*")\Q$ENV{ID}\E\@\Q$ENV{OLD}\E"/$1$ENV{ID}\@$ENV{NEW}"/' "$1"
}
