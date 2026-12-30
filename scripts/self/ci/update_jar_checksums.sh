#!/bin/bash
#######################################
# Description:
#   Refresh the SHA-256 of the JDBC and AWS SDK JARs after their version changed.
#   Renovate bumps the versions but cannot compute these digests (Maven artifacts), so on-ci-schemaspy-update-checksum.yaml runs this on its branch.
#   For every JAR whose URL has no pinned digest, download it and rewrite the pinned URL and digest of the
#   library and the default of the *_checksum input of the workflow together.
#
# Usage:
#   bash scripts/self/ci/update_jar_checksums.sh [LIBRARY WORKFLOW]
#
# Design Rules:
#   - The versions come from the library (scripts/db/lib/pinned_download.sh); this script never picks a version
#   - Every JAR is downloaded before the first edit, so a failed download changes nothing
#   - The digest is computed from the downloaded JAR (trust on first use): review the release before merging
#
# Output:
#   One line per JAR (updated or current) on stdout; edits both files in place
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

#######################################
# replace_pins: Rewrite the URL and digest of one JAR in both files
#
# Globals:
#   None
#
# Arguments:
#   $1 - Library file
#   $2 - Workflow file
#   $3 - Workflow checksum input name
#   $4 - New URL
#   $5 - New digest
#
# Outputs:
#   None
#
# Returns:
#   0 on success, 1 when a file does not hold exactly one pin of the JAR
#######################################
function replace_pins {
    local library="$1" workflow="$2" input_name="$3" url="$4" digest="$5"
    # File name up to the version: the same JAR at any version
    local stem="/${url##*/}"
    stem="${stem%-*}-"

    [[ $(grep -cF -- "${stem}" <(grep -E '^        "https://' "${library}")) -eq 1 ]] || return 1
    [[ $(grep -A1 -E "^      ${input_name}:$" "${workflow}" | grep -cE '^        default: "[0-9a-f]{64}"') -eq 1 ]] || return 1
    sed -i -E "\\|^        \"https://.*${stem}|{s|\"[^\"]*\"|\"${url}\"|;n;s|\"[0-9a-f]{64}\"|\"${digest}\"|}" "${library}"
    sed -i -E "/^      ${input_name}:$/{n;s|\"[0-9a-f]{64}\"|\"${digest}\"|}" "${workflow}"
}

#######################################
# main: Refresh every JAR without a pinned digest
#
# Globals:
#   SCRIPT_DIR
#
# Arguments:
#   $1 - Library file (optional)
#   $2 - Workflow file (optional)
#
# Outputs:
#   One line per JAR to stdout
#
# Returns:
#   0 on success, 1 on a failed download or an unexpected file layout
#######################################
function main {
    local root="${SCRIPT_DIR}/../../.."
    local library="${1:-${root}/scripts/db/lib/pinned_download.sh}"
    local workflow="${2:-${root}/.github/workflows/cd-aws-schemaspy.yaml}"
    local -A input_names=(
        ["aws-sdk-core"]=aws_sdk_core_checksum
        [mysql]=jdbc_mysql_checksum
        [pgsql]=jdbc_postgresql_checksum
        [redshift]=jdbc_redshift_checksum
    )
    local -A digests=()
    local name url tmp

    # shellcheck source=/dev/null
    source "${library}"
    tmp="$(mktemp)"
    # shellcheck disable=SC2064 # expand now: tmp is local
    trap "rm -f '${tmp}'" EXIT

    for name in aws-sdk-core mysql pgsql redshift; do
        url="$(artifact_url "${name}")"
        if pinned_sha256 "${url}" > /dev/null; then
            echo "current ${name}: ${url}"
            continue
        fi
        curl -fsSL "${url}" -o "${tmp}" || {
            echo "failed ${name}: cannot download ${url}" >&2
            return 1
        }
        digests["${name}"]="$(sha256_of "${tmp}")"
    done
    for name in "${!digests[@]}"; do
        url="$(artifact_url "${name}")"
        replace_pins "${library}" "${workflow}" "${input_names[${name}]}" "${url}" "${digests[${name}]}" || {
            echo "failed ${name}: expected one pin in ${library} and one ${input_names[${name}]} in ${workflow}" >&2
            return 1
        }
        echo "updated ${name}: ${url}"
    done
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
