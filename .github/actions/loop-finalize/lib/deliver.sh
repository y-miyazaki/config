#!/bin/bash
#######################################
# Description:
#   Deliver the loop message (Issue comment, PR review, or new Issues) for loop-finalize.
#   Entry point of the Deliver Message step; the work is deliver_message_send.
#
# Usage:
#   DELIVERY=issue_comment LOOP_MESSAGE_DIR=... TARGET_JSON=... GH_TOKEN=... \
#   GITHUB_REPOSITORY=owner/name LOOP_FAILURE_FILE=... bash lib/deliver.sh
#
# Design Rules:
#   - Decides nothing itself: every input is read by deliver_message_send (lib/internal/deliver_message.sh)
#   - Exit status is the status of deliver_message_send
#
# Output:
#   Optional GITHUB_OUTPUT key: outcome (set by deliver_message_send)
#
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./internal/_init.sh disable=SC1091
source "${SCRIPT_DIR}/internal/_init.sh"

#######################################
# main: Deliver the loop message
#
# Globals:
#   See deliver_message_send (lib/internal/deliver_message.sh)
#
# Arguments:
#   None
#
# Outputs:
#   Annotations from deliver_message_send
#
# Returns:
#   Exit status of deliver_message_send
#
#######################################
function main {
    deliver_message_send
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
