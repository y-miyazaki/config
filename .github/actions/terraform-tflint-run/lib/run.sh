#!/bin/bash
#######################################
# Description:
#   Resolve the TFLint config path (MODE=config) or lint the modules directories (MODE=modules).
#
# Usage:
#   MODE=config TERRAFORM_PATH=infra TFLINT_CONFIG_PATH= bash run.sh
#   MODE=modules MODULES_PATH=modules TFLINT_RESOLVED_CONFIG=/abs/.tflint.hcl bash run.sh
#
# Design Rules:
#   - Config priority: TFLINT_CONFIG_PATH (as given, then under GITHUB_WORKSPACE; missing is an error), then
#     TERRAFORM_PATH/.tflint.hcl, then ./.tflint.hcl, else an empty path
#   - Modules: each directory holding *.tf is linted with its own .tflint.hcl, else the resolved config, else ./.tflint.hcl
#   - MODE must be config or modules; anything else exits 1
#
# Output:
#   path=<absolute config path or empty> on GITHUB_OUTPUT (MODE=config)
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

#######################################
# lint_modules: Lint every directory under MODULES_PATH that holds Terraform files
#
# Globals:
#   MODULES_PATH, TFLINT_RESOLVED_CONFIG
#
# Returns:
#   0 when MODULES_PATH is empty or missing or every module passes; non-zero on the first failing module
#######################################
function lint_modules {
    local root_config="${TFLINT_RESOLVED_CONFIG:-}"
    local dir=""
    local module_args=()

    if [[ -z ${MODULES_PATH:-} || ! -d ${MODULES_PATH} ]]; then
        return 0
    fi
    if [[ -z ${root_config} && -f ".tflint.hcl" ]]; then
        root_config="$(realpath ".tflint.hcl")"
    fi
    while IFS= read -r dir; do
        module_args=(-f compact --chdir "${dir}")
        if [[ -f "${dir}/.tflint.hcl" ]]; then
            module_args+=(--config "$(realpath "${dir}/.tflint.hcl")")
        elif [[ -n ${root_config} ]]; then
            module_args+=(--config "${root_config}")
        fi
        tflint --init "${module_args[@]}" > /dev/null 2>&1 || true
        tflint "${module_args[@]}"
    done < <(find "${MODULES_PATH}" -name "*.tf" -exec dirname {} \; | sort -u)
}

#######################################
# resolve_config: Write the resolved TFLint config path to GITHUB_OUTPUT
#
# Globals:
#   GITHUB_OUTPUT, GITHUB_WORKSPACE, TERRAFORM_PATH, TFLINT_CONFIG_PATH
#
# Outputs:
#   path=<absolute path or empty>
#
# Returns:
#   0 on success; 1 when an explicit TFLINT_CONFIG_PATH does not exist
#######################################
function resolve_config {
    local path=""

    if [[ -n ${TFLINT_CONFIG_PATH:-} ]]; then
        if [[ -f ${TFLINT_CONFIG_PATH} ]]; then
            path="$(realpath "${TFLINT_CONFIG_PATH}")"
        elif [[ -f "${GITHUB_WORKSPACE:-}/${TFLINT_CONFIG_PATH}" ]]; then
            path="$(realpath "${GITHUB_WORKSPACE}/${TFLINT_CONFIG_PATH}")"
        else
            echo "TFLINT_CONFIG_PATH not found: ${TFLINT_CONFIG_PATH}" >&2
            return 1
        fi
    elif [[ -f "${TERRAFORM_PATH:-}/.tflint.hcl" ]]; then
        path="$(realpath "${TERRAFORM_PATH}/.tflint.hcl")"
    elif [[ -f ".tflint.hcl" ]]; then
        path="$(realpath ".tflint.hcl")"
    fi
    echo "path=${path}" >> "${GITHUB_OUTPUT:?GITHUB_OUTPUT is required}"
}

#######################################
# main: Dispatch on MODE
#
# Globals:
#   MODE
#
# Returns:
#   Exit status of the selected task; 1 for an unknown mode
#######################################
function main {
    case "${MODE:-}" in
        config) resolve_config ;;
        modules) lint_modules ;;
        *)
            echo "::error::mode must be config or modules: ${MODE:-}" >&2
            return 1
            ;;
    esac
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
