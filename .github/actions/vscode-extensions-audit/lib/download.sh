#!/bin/bash
#######################################
# Description:
#   Download the extensions listed in ${RUNNER_TEMP}/vsix-ids.txt as VSIX files into ${RUNNER_TEMP}/vsix.
#   Extensions are only downloaded, never installed or executed.
#
# Usage:
#   REGISTRY=marketplace|openvsx VSIX_AUDIT_DIGEST=sha256:<64 hex> RUNNER_TEMP=<dir> bash download.sh
#
# Design Rules:
#   - marketplace downloads through the vsix-audit container image pinned by digest.
#   - openvsx downloads through the Open VSX API, because vsix-audit cannot choose a target platform and
#     extensions published only as platform builds (for example anthropic.claude-code) return 404:
#     the universal build is used, else linux-x64.
#   - A download URL outside https://open-vsx.org/ is rejected.
#   - Files this script downloads are made world-readable (the scan container mounts the directory read-only and may run as another uid); files written by the marketplace container are owned by it and not touched.
#
# Output:
#   VSIX files under ${RUNNER_TEMP}/vsix; progress lines on stdout
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# download_openvsx: Download one extension from Open VSX
#
# Globals:
#   None
#
# Arguments:
#   $1 - extension entry (publisher.name or publisher.name@version)
#   $2 - output directory
#
# Outputs:
#   Progress to stdout; ::error:: lines to stdout
#
# Returns:
#   0 on success; 1 when no usable build exists or the URL is not on open-vsx.org
#######################################
function download_openvsx {
    local entry="$1"
    local work_dir="$2"
    local name="${entry%@*}"
    local version=""
    local api url

    if [[ ${entry} == *@* ]]; then
        version="${entry#*@}"
    fi
    api="https://open-vsx.org/api/${name%%.*}/${name#*.}${version:+/${version}}"
    url="$(curl -fsSL --max-time 60 "${api}" | jq -r '.downloads.universal // .downloads["linux-x64"] // empty')"
    if [[ -z ${url} ]]; then
        echo "::error::no universal or linux-x64 build on Open VSX: ${entry}"
        return 1
    fi
    if [[ ${url} != https://open-vsx.org/* ]]; then
        echo "::error::unexpected Open VSX download URL for ${entry}: ${url}"
        return 1
    fi
    echo "Downloading: openvsx:${entry} (${url##*/})"
    curl -fsSL --max-time 300 -o "${work_dir}/${name}${version:+-${version}}.vsix" "${url}"
    # umask 027 leaves the file unreadable for the scan container, which may run as another uid
    chmod a+r "${work_dir}/${name}${version:+-${version}}.vsix"
}

#######################################
# main: Download every listed extension
#
# Globals:
#   REGISTRY          - marketplace or openvsx
#   RUNNER_TEMP       - directory holding vsix-ids.txt and receiving vsix/
#   VSIX_AUDIT_DIGEST - vsix-audit image digest
#
# Arguments:
#   None
#
# Outputs:
#   Progress to stdout
#
# Returns:
#   Non-zero when a download fails
#######################################
function main {
    local work_dir="${RUNNER_TEMP}/vsix"
    local image="ghcr.io/trailofbits/vsix-audit@${VSIX_AUDIT_DIGEST}"
    local entry

    mkdir -p "${work_dir}"
    chmod 0777 "${work_dir}"
    docker pull --quiet "${image}"
    while IFS= read -r entry; do
        if [[ ${REGISTRY} == "openvsx" ]]; then
            download_openvsx "${entry}" "${work_dir}"
            continue
        fi
        docker run --rm --mount "type=bind,src=${work_dir},dst=/work" \
            "${image}" download "${entry}" -o /work
    done < "${RUNNER_TEMP}/vsix-ids.txt"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
