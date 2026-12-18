#!/bin/bash
#######################################
# Description:
#   Install Session Manager plugin and resolve EC2 bastion instance ID.
#
# Usage:
#   BASTION_INSTANCE_ID=i-123 BASTION_TAG_NAME='*bastion*' \
#     SESSION_MANAGER_PLUGIN_VERSION=1.2.896.0 bash lib/connect.sh
#
# Design Rules:
#   - Use explicit bastion instance ID when provided
#   - Auto-detect running instance by Name tag when ID is empty
#   - Install the Session Manager plugin from a versioned URL, never "latest", and
#     only after its .deb.sig verifies against the AWS signer key pinned in
#     lib/internal/session-manager-plugin.gpg (fingerprint checked too)
#   - NOTE: AWS publishes no checksum, only a GPG signature; the key and fingerprint come
#     from https://docs.aws.amazon.com/systems-manager/latest/userguide/install-plugin-linux-verify-signature.html
#
# Output:
#   bastion_id on GITHUB_OUTPUT
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# Global variables
#######################################
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Primary key fingerprint of the AWS Session Manager plugin signer key.
readonly SESSION_MANAGER_PLUGIN_FINGERPRINT="7959637124CE093AD501D47A2C4D4AFF6F6757EE" # pragma: allowlist secret

#######################################
# install_session_manager_plugin: Install the pinned Session Manager plugin after GPG verification
#
# Globals:
#   SCRIPT_DIR - Directory of this script (locates the pinned signer key)
#   SESSION_MANAGER_PLUGIN_FINGERPRINT - Expected primary key fingerprint
#   SESSION_MANAGER_PLUGIN_VERSION - Plugin version to install (required)
#
# Arguments:
#   None
#
# Outputs:
#   Progress and errors on STDOUT/STDERR
#
# Returns:
#   Non-zero when the version is invalid, a download fails, the key fingerprint
#   differs, or the signature does not verify (nothing is installed then)
#
#######################################
function install_session_manager_plugin {
    local base_url=""
    local fingerprint=""
    local gnupg_home=""
    local plugin_deb=""

    if ! [[ ${SESSION_MANAGER_PLUGIN_VERSION:-} =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
        echo "Error: invalid session_manager_plugin_version: ${SESSION_MANAGER_PLUGIN_VERSION:-<empty>}" >&2
        return 1
    fi
    base_url="https://s3.amazonaws.com/session-manager-downloads/plugin/${SESSION_MANAGER_PLUGIN_VERSION}/ubuntu_64bit"

    echo "Installing AWS Session Manager plugin ${SESSION_MANAGER_PLUGIN_VERSION}..."
    gnupg_home="$(mktemp -d "${TMPDIR:-/tmp}/session-manager-plugin-gnupg.XXXXXX")"
    plugin_deb="${gnupg_home}/session-manager-plugin.deb"
    trap 'rm -rf "${gnupg_home:-}"' RETURN
    chmod 700 "${gnupg_home}"

    curl -fsSL "${base_url}/session-manager-plugin.deb" -o "${plugin_deb}" || return 1
    curl -fsSL "${base_url}/session-manager-plugin.deb.sig" -o "${plugin_deb}.sig" || return 1

    # A keyring holding only the pinned key means a good signature can only come from AWS.
    GNUPGHOME="${gnupg_home}" gpg --batch --quiet --import "${SCRIPT_DIR}/internal/session-manager-plugin.gpg" || return 1
    fingerprint="$(GNUPGHOME="${gnupg_home}" gpg --batch --with-colons --fingerprint | awk -F: '$1 == "pub" {pubs++} $1 == "fpr" {fprs++; if (fprs == 1) fp = $10} END {if (pubs == 1 && fprs == 1) print fp}')"
    if [[ ${fingerprint} != "${SESSION_MANAGER_PLUGIN_FINGERPRINT}" ]]; then
        echo "Error: Session Manager plugin signer key fingerprint mismatch: ${fingerprint:-<none>}" >&2
        return 1
    fi
    if ! GNUPGHOME="${gnupg_home}" gpg --batch --verify "${plugin_deb}.sig" "${plugin_deb}"; then
        echo "Error: Session Manager plugin signature verification failed; not installing" >&2
        return 1
    fi

    sudo dpkg -i "${plugin_deb}"
}

#######################################
# setup_bastion_connection: Resolve bastion and verify SSM connectivity
#
# Globals:
#   BASTION_INSTANCE_ID, BASTION_TAG_NAME, GITHUB_OUTPUT, SESSION_MANAGER_PLUGIN_VERSION
#
# Arguments:
#   None
#
# Outputs:
#   Writes bastion_id to GITHUB_OUTPUT
#
# Returns:
#   Exits non-zero when bastion cannot be resolved
#
#######################################
function setup_bastion_connection {
    local bastion_id=""
    local instance_count=""

    echo "Setting up EC2 Bastion connection via AWS Systems Manager Session Manager"

    install_session_manager_plugin

    if [[ -n ${BASTION_INSTANCE_ID} ]]; then
        if ! [[ ${BASTION_INSTANCE_ID} =~ ^i-[0-9a-f]+$ ]]; then
            echo "Error: invalid bastion_instance_id format: ${BASTION_INSTANCE_ID}" >&2
            return 1
        fi
        bastion_id="${BASTION_INSTANCE_ID}"
        echo "Using specified Bastion instance ID: ${bastion_id}"
    else
        if [[ -z ${BASTION_TAG_NAME} || ! ${BASTION_TAG_NAME} =~ ^[a-zA-Z0-9*_.-]+$ ]]; then
            echo "Error: invalid bastion_tag_name filter: ${BASTION_TAG_NAME:-<empty>}" >&2
            return 1
        fi
        echo "Auto-detecting Bastion instance with tag Name=${BASTION_TAG_NAME}..."
        instance_count=$(aws ec2 describe-instances \
            --filters "Name=tag:Name,Values=${BASTION_TAG_NAME}" "Name=instance-state-name,Values=running" \
            --query 'length(Reservations[].Instances[])' \
            --output text)
        if [[ ${instance_count} != "1" ]]; then
            echo "Error: expected exactly one running Bastion instance for tag Name=${BASTION_TAG_NAME}, found ${instance_count}" >&2
            return 1
        fi
        bastion_id=$(aws ec2 describe-instances \
            --filters "Name=tag:Name,Values=${BASTION_TAG_NAME}" "Name=instance-state-name,Values=running" \
            --query 'Reservations[0].Instances[0].InstanceId' \
            --output text)

        if [[ -z ${bastion_id} ]]; then
            echo "Error: No running Bastion instance found with tag Name=${BASTION_TAG_NAME}" >&2
            echo "Please specify bastion_instance_id explicitly or check the bastion_tag_name filter" >&2
            return 1
        fi

        echo "Auto-detected Bastion instance ID: ${bastion_id}"
    fi

    echo "bastion_id=${bastion_id}" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"

    echo "Verifying Session Manager connectivity to ${bastion_id}..."
    aws ssm describe-instance-information --filters "Key=InstanceIds,Values=${bastion_id}" --query 'InstanceInformationList[*].[InstanceId,PingStatus]' --output table

    echo "Bastion setup completed successfully"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    setup_bastion_connection
fi
