#!/bin/bash
#######################################
# Description:
#   Downloads shared lint configs and pre-commit configuration for Go, Python or
#   Terraform projects from the config distribution repository.
#
# Usage:
#   bash install.sh --type go|python|terraform [OPTIONS] [target_dir]
#   bash <(curl -sL https://raw.githubusercontent.com/y-miyazaki/config/main/install.sh) --type go
#
# Design Rules:
#   - Existing files are not overwritten unless --force is given (idempotent).
#   - ruff.toml is never placed (even with --force) when the project has its own ruff configuration.
#   - All files are fetched from the commit REPO_REF, never from a moving branch.
#   - REPO_REF is rewritten by scripts/self/ci/pin_config_actions.sh on each release.
#   - A file is downloaded to <dest>.part and moved into place only after curl succeeds,
#     so an interrupted download never leaves a truncated file that a re-run would skip.
#
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

#######################################
# Global variables
#######################################
# Commit of y-miyazaki/config that the files are fetched from
readonly REPO_REF="cd3d0e3eff270d8629731b68673ee68a978885ba" # v1.12.27 # pragma: allowlist secret
# Source repository raw URL base
readonly REPO_RAW_BASE="https://raw.githubusercontent.com/y-miyazaki/config/${REPO_REF}"

# Mapping: destination filename:source filename in repository
# Uses colon-separated pairs for bash 3.2 compatibility (no associative arrays).
readonly COMMON_FILE_PAIRS=(
    ".commitlintrc.yaml:.commitlintrc.yaml"
    ".editorconfig:.editorconfig"
    ".betterleaks.toml:.betterleaks.toml"
    ".markdown-link-check.json:.markdown-link-check.json"
    ".markdownlint-cli2.yaml:.markdownlint-cli2.yaml"
    "trivy.yaml:trivy.yaml"
)
readonly GO_FILE_PAIRS=(
    ".golangci.yaml:.golangci.yaml"
    ".pre-commit-config.yaml:.pre-commit-config-go.yaml"
)
# pytest.ini is project-specific, so it is not distributed
readonly PYTHON_FILE_PAIRS=(
    ".pre-commit-config.yaml:.pre-commit-config-python.yaml"
    "ruff.toml:ruff.toml"
)
readonly TERRAFORM_FILE_PAIRS=(
    ".pre-commit-config.yaml:.pre-commit-config-terraform.yaml"
    ".tflint.hcl:.tflint.hcl"
)

# Partial download in progress (removed on exit)
PART_FILE=""

#######################################
# show_usage: Display usage information
#
# Arguments:
#   $1 - exit status (optional, default 0; use 1 after an invalid option)
#
# Globals:
#   None
#
# Outputs:
#   Usage text to stdout
#
# Returns:
#   exits with the given status
#
#######################################
show_usage() {
    cat << EOF
Usage: install.sh --type go|python|terraform [OPTIONS] [target_dir]

Install shared project configurations from y-miyazaki/config.

Options:
  -h, --help          Show this help message
  -f, --force         Overwrite existing files
  -t, --type TYPE     Project type: go, python or terraform (required)

Arguments:
  target_dir    Target directory (default: current directory)

Examples:
  install.sh --type go
  install.sh --type python
  install.sh --type terraform /path/to/project
  install.sh --type go --force .
EOF
    exit "${1:-0}"
}

#######################################
# parse_arguments: Parse command line arguments
#
# Arguments:
#   $@ - command line arguments
#
# Globals:
#   TARGET_DIR - target directory for installation
#   TARGET_SET - whether a target_dir argument was given
#   FORCE - whether to overwrite existing files
#   TYPE - project type (go, python or terraform)
#
# Outputs:
#   Error messages to stderr
#
# Returns:
#   0 on success, exits 1 on invalid arguments
#
#######################################
parse_arguments() {
    FORCE=false
    TARGET_DIR="."
    TARGET_SET=false
    TYPE=""

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h | --help)
                show_usage
                ;;
            -f | --force)
                FORCE=true
                shift
                ;;
            -t | --type)
                if [[ $# -lt 2 ]]; then
                    echo "Error: $1 requires a value" >&2
                    show_usage 1
                fi
                TYPE="$2"
                shift 2
                ;;
            -*)
                echo "Error: Unknown option: $1" >&2
                show_usage 1
                ;;
            *)
                if [[ ${TARGET_SET} == "true" ]]; then
                    echo "Error: Unexpected argument: $1 (target_dir is already set to ${TARGET_DIR})" >&2
                    show_usage 1
                fi
                TARGET_DIR="$1"
                TARGET_SET=true
                shift
                ;;
        esac
    done

    case "${TYPE}" in
        go | python | terraform) ;;
        "")
            echo "Error: --type is required (go, python or terraform)" >&2
            show_usage 1
            ;;
        *)
            echo "Error: Unknown type: ${TYPE} (expected go, python or terraform)" >&2
            show_usage 1
            ;;
    esac
}

#######################################
# cleanup: Remove the partial download on exit
#
# Arguments:
#   None
#
# Globals:
#   PART_FILE - partial download in progress
#
# Outputs:
#   None
#
# Returns:
#   None
#
#######################################
cleanup() {
    if [[ -n ${PART_FILE} ]]; then
        rm -f "${PART_FILE}"
    fi
}

#######################################
# has_external_ruff_config: Detect a ruff configuration the project already owns
#
# Description:
#   ruff reads .ruff.toml before ruff.toml before pyproject.toml. A ruff.toml placed next to a
#   pyproject.toml [tool.ruff] table would silently override the project's own settings, and next to
#   a .ruff.toml it would be ignored; either way the project's configuration is kept as it is.
#
# Arguments:
#   $1 - target directory
#
# Globals:
#   None
#
# Outputs:
#   None
#
# Returns:
#   0 when the project has its own ruff configuration, 1 otherwise
#
#######################################
has_external_ruff_config() {
    local dir="$1"
    [[ -f "${dir}/.ruff.toml" ]] && return 0
    [[ -f "${dir}/pyproject.toml" ]] && grep -Eq '^[[:space:]]*\[[[:space:]]*tool\.ruff([].[:space:]]|$)' "${dir}/pyproject.toml"
}

#######################################
# install_file: Download a single file from the repository
#
# Arguments:
#   $1 - source filename in repository
#   $2 - destination file path
#
# Globals:
#   REPO_RAW_BASE - base URL for file downloads
#   FORCE - whether to overwrite existing files
#   PART_FILE - set to the partial download while it exists
#
# Outputs:
#   Progress and error messages to stderr
#
# Returns:
#   0 on success, 1 on download failure
#
#######################################
install_file() {
    local src="$1"
    local dest="$2"
    local url="${REPO_RAW_BASE}/${src}"

    if [[ -f ${dest} ]] && [[ ${FORCE} == "false" ]]; then
        echo "  [skip] $(basename "${dest}") (already exists)" >&2
        return 0
    fi

    echo "  [install] $(basename "${dest}")" >&2
    PART_FILE="${dest}.part"
    if ! curl -sSfL "${url}" -o "${PART_FILE}"; then
        echo "  [error] Failed to download: ${url}" >&2
        rm -f "${PART_FILE}"
        PART_FILE=""
        return 1
    fi
    mv "${PART_FILE}" "${dest}"
    PART_FILE=""
}

#######################################
# main: Download and install configuration files
#
# Arguments:
#   $@ - command line arguments
#
# Globals:
#   TARGET_DIR - target directory for installation
#   TYPE - project type (go, python or terraform)
#   COMMON_FILE_PAIRS, GO_FILE_PAIRS, PYTHON_FILE_PAIRS, TERRAFORM_FILE_PAIRS - destination:source mappings
#
# Outputs:
#   Progress messages to stdout, errors to stderr
#
# Returns:
#   0 on success, 1 on failure
#
#######################################
main() {
    # EXIT also runs on signal exit; INT/TERM must stop the script, not just clean up
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    parse_arguments "$@"

    if [[ ! -d ${TARGET_DIR} ]]; then
        echo "Error: target directory not found: ${TARGET_DIR}" >&2
        exit 1
    fi

    if ! command -v curl > /dev/null 2>&1; then
        echo "Error: curl is required but not installed." >&2
        exit 1
    fi

    local -a pairs
    case "${TYPE}" in
        go) pairs=("${COMMON_FILE_PAIRS[@]}" "${GO_FILE_PAIRS[@]}") ;;
        python) pairs=("${COMMON_FILE_PAIRS[@]}" "${PYTHON_FILE_PAIRS[@]}") ;;
        *) pairs=("${COMMON_FILE_PAIRS[@]}" "${TERRAFORM_FILE_PAIRS[@]}") ;;
    esac

    echo "Installing ${TYPE} project configurations to: ${TARGET_DIR}"

    local error_count=0
    local pair dest src
    for pair in "${pairs[@]}"; do
        dest="${pair%%:*}"
        src="${pair#*:}"

        if [[ ${dest} == "ruff.toml" ]] && has_external_ruff_config "${TARGET_DIR}"; then
            echo "  [skip] ruff.toml (the project already has its own ruff configuration)" >&2
            continue
        fi

        if ! install_file "${src}" "${TARGET_DIR}/${dest}"; then
            error_count=$((error_count + 1))
        fi
    done

    if [[ ${error_count} -gt 0 ]]; then
        echo "" >&2
        echo "Completed with ${error_count} error(s)." >&2
        return 1
    fi

    echo ""
    echo "Done. Next steps:"
    if [[ ${TYPE} == "go" ]]; then
        echo "  1. Run 'prek install && prek install --hook-type commit-msg'"
        echo "  2. Customize .golangci.yaml for your project if needed"
    elif [[ ${TYPE} == "python" ]]; then
        echo "  1. Run 'prek install && prek install --hook-type commit-msg'"
        echo "  2. Customize ruff.toml for your project if needed"
        echo "  3. Add a pytest.ini (or [tool.pytest.ini_options]) for your project's tests"
    else
        echo "  1. Run 'terraform init' to initialize providers"
        echo "  2. Run 'tflint --init' to initialize tflint plugins"
        echo "  3. Run 'prek install && prek install --hook-type commit-msg'"
        echo "  4. Customize .tflint.hcl for your project if needed"
    fi
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
