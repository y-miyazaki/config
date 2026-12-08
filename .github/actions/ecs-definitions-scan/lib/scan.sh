#!/bin/bash
#######################################
# Description:
#   Scan ecspresso service and ecschedule scheduled task directories and write matrix JSON to GITHUB_OUTPUT.
#
# Usage:
#   ECSPRESSO_BASE_DIR=ecs ECSPRESSO_CONFIG=ecspresso.jsonnet ECSCHEDULE_BASE_DIR= ECSCHEDULE_CONFIG= bash scan.sh
#
# Design Rules:
#   - A matrix entry is {"name": <directory name>, "path": <directory>}, sorted by config file path
#   - A missing ecspresso base directory or no ecspresso config is an error; scheduled tasks are optional
#
# Output:
#   service_matrix, has_scheduled_tasks and scheduled_task_matrix on GITHUB_OUTPUT
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

#######################################
# scan_matrix: Print the {name, path} matrix of directories holding a config file
#
# Arguments:
#   $1 - base directory
#   $2 - config file name
#
# Outputs:
#   Compact JSON array on stdout ([] when nothing is found)
#
# Returns:
#   0
#######################################
function scan_matrix {
    find "$1" -maxdepth 2 -name "$2" -type f | sort \
        | jq -Rnc '[inputs | sub("/[^/]*$"; "") as $dir | {name: ($dir | split("/") | last), path: $dir}]'
}

#######################################
# main: Scan both trees and write the outputs
#
# Globals:
#   ECSCHEDULE_BASE_DIR, ECSCHEDULE_CONFIG, ECSPRESSO_BASE_DIR, ECSPRESSO_CONFIG, GITHUB_OUTPUT
#
# Returns:
#   0 on success; 1 when the ecspresso base directory or config is missing
#######################################
function main {
    local service_matrix=""
    local scheduled_task_matrix="[]"
    local has_scheduled_tasks="false"

    if [[ ! -d ${ECSPRESSO_BASE_DIR} ]]; then
        echo "Error: ecspresso base directory '${ECSPRESSO_BASE_DIR}' does not exist" >&2
        return 1
    fi
    service_matrix=$(scan_matrix "${ECSPRESSO_BASE_DIR}" "${ECSPRESSO_CONFIG}")
    if [[ ${service_matrix} == "[]" ]]; then
        echo "Error: No ${ECSPRESSO_CONFIG} found in ${ECSPRESSO_BASE_DIR}" >&2
        return 1
    fi

    if [[ -n ${ECSCHEDULE_BASE_DIR:-} && -d ${ECSCHEDULE_BASE_DIR} ]]; then
        scheduled_task_matrix=$(scan_matrix "${ECSCHEDULE_BASE_DIR}" "${ECSCHEDULE_CONFIG}")
        if [[ ${scheduled_task_matrix} != "[]" ]]; then
            has_scheduled_tasks="true"
        fi
    fi

    {
        echo "service_matrix=${service_matrix}"
        echo "has_scheduled_tasks=${has_scheduled_tasks}"
        echo "scheduled_task_matrix=${scheduled_task_matrix}"
    } >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
    echo "Generated service matrix: ${service_matrix}"
    echo "Has scheduled tasks: ${has_scheduled_tasks}"
    echo "Scheduled task matrix: ${scheduled_task_matrix}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
