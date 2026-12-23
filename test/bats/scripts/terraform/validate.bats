#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/terraform/validate.sh

# Use cases:
# - parse_arguments sets VERBOSE on -v
# - parse_arguments sets GENERATE_DOCS on -d
# - parse_arguments sets AUTO_FIX on -f
# - parse_arguments collects positional args as TARGET_DIRS
# - parse_arguments fails on unknown option
# - parse_arguments sets GENERATE_DOCS on -g
# - parse_arguments sets the order options with --check-order and rejects them without it
# - run_attribute_order_check passes --alphabetical and --meta-keys to check_attr_order.py only when requested
# - --changed-only exits 0 without scanning when no Terraform file changed
# - --changed-only fails for a target directory that does not exist
# - --changed-only scans only directories with changed Terraform files
# - resolve_changed_module_dirs maps files to the nearest directory with tf files and drops nested modules
# - resolve_changed_module_dirs skips files with no module above them
# - resolve_changed_module_dirs selects the nearest surviving ancestor module for a removed directory
# - resolve_changed_module_dirs returns . when the current directory is the module
# - run_recursive_validation warns and skips a non-existent target directory
# - parse_arguments maps a file argument to its directory
# - -q discards stdout and keeps the VALIDATION_RESULT block on stderr
# - -q combined with -v is rejected
# - show_usage example uses -g, not the deprecated -d
# - a missing path argument fails without --changed-only; directory and file paths pass

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    export VERBOSE=false
    export GENERATE_DOCS=false
    export AUTO_FIX=false
    export CHECK_ORDER=false
    export ORDER_ALPHABETICAL=false
    export ORDER_META_KEYS=false
    TARGET_DIRS=()

    bats_source_rel "scripts/lib/all.sh"

    # Source only the parse_arguments function (avoid main execution)
    eval "$(sed -n '/^function parse_arguments/,/^}/p' scripts/terraform/validate.sh)"
}

@test "parse_arguments sets VERBOSE on -v" {
    parse_arguments -v
    [ "$VERBOSE" = "true" ]
}

@test "parse_arguments sets GENERATE_DOCS on -d" {
    parse_arguments -d
    [ "$GENERATE_DOCS" = "true" ]
}

@test "parse_arguments sets AUTO_FIX on -f" {
    parse_arguments -f
    [ "$AUTO_FIX" = "true" ]
}

@test "parse_arguments collects positional args as TARGET_DIRS" {
    mkdir -p "${BATS_TEST_TMPDIR}/base" "${BATS_TEST_TMPDIR}/monitor"
    parse_arguments "${BATS_TEST_TMPDIR}/base" "${BATS_TEST_TMPDIR}/monitor"
    [ "${#TARGET_DIRS[@]}" -eq 2 ]
    [ "${TARGET_DIRS[0]}" = "${BATS_TEST_TMPDIR}/base" ]
    [ "${TARGET_DIRS[1]}" = "${BATS_TEST_TMPDIR}/monitor" ]
}

@test "parse_arguments maps a file argument to its directory" {
    mkdir -p "${BATS_TEST_TMPDIR}/mod"
    : > "${BATS_TEST_TMPDIR}/mod/main.tf"
    parse_arguments "${BATS_TEST_TMPDIR}/mod/main.tf" "${BATS_TEST_TMPDIR}/mod"
    [ "${#TARGET_DIRS[@]}" -eq 2 ]
    [ "${TARGET_DIRS[0]}" = "${BATS_TEST_TMPDIR}/mod" ]
    [ "${TARGET_DIRS[1]}" = "${BATS_TEST_TMPDIR}/mod" ]
}

@test "parse_arguments fails on unknown option" {
    run parse_arguments --unknown
    [ "$status" -ne 0 ]
}

@test "parse_arguments sets GENERATE_DOCS on -g" {
    parse_arguments -g
    [ "$GENERATE_DOCS" = "true" ]
}

@test "parse_arguments rejects order options without --check-order" {
    run parse_arguments --order-alphabetical
    [ "$status" -ne 0 ]
    [[ $output == *"require --check-order"* ]]
    run parse_arguments --order-meta-keys
    [ "$status" -ne 0 ]
}

@test "parse_arguments sets the order options with --check-order" {
    parse_arguments -o --order-alphabetical --order-meta-keys
    [ "$CHECK_ORDER" = "true" ]
    [ "$ORDER_ALPHABETICAL" = "true" ]
    [ "$ORDER_META_KEYS" = "true" ]
}

@test "run_attribute_order_check passes the order options only when requested" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    printf '#!/bin/bash\necho "ARGS: $*"\n' > "${BATS_TEST_TMPDIR}/bin/python3"
    chmod +x "${BATS_TEST_TMPDIR}/bin/python3"
    run bash -c "source '$(bats_workspace_root)/scripts/terraform/validate.sh' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH && run_attribute_order_check"
    [ "$status" -eq 0 ]
    [[ $output == *"check_attr_order.py ."* ]]
    [[ $output != *"--alphabetical"* ]]
    run bash -c "source '$(bats_workspace_root)/scripts/terraform/validate.sh' && PATH='${BATS_TEST_TMPDIR}/bin':\$PATH && ORDER_ALPHABETICAL=true ORDER_META_KEYS=true && run_attribute_order_check"
    [ "$status" -eq 0 ]
    [[ $output == *"--alphabetical --meta-keys"* ]]
}

@test "run_recursive_validation warns and skips a non-existent target directory" {
    run bash -c "source '$(bats_workspace_root)/scripts/terraform/validate.sh' && TARGET_DIRS=('${BATS_TEST_TMPDIR}/missing') && run_recursive_validation"
    [ "$status" -eq 0 ]
    [[ $output == *"Skipping non-existent directory for validation"* ]]
}

@test "show_usage example uses -g, not the deprecated -d" {
    run bash "$(bats_workspace_root)/scripts/terraform/validate.sh" --help
    [ "$status" -eq 0 ]
    [[ $output == *"-g modules/aws/vpc"* ]]
    [[ $output != *"-d modules/aws/vpc"* ]]
}

@test "--changed-only exits 0 without scanning when no terraform file changed" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    echo 'x' > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    run bash -c "cd '${repo}' && '$(bats_workspace_root)/scripts/terraform/validate.sh' --changed-only"
    [ "$status" -eq 0 ]
}

@test "--changed-only scans only directories with changed terraform files" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    mkdir -p "${repo}/m1" "${repo}/m2"
    echo '# a' > "${repo}/m1/main.tf"
    echo '# b' > "${repo}/m2/main.tf"
    bats_git_commit "${repo}" init
    echo '# c' >> "${repo}/m2/main.tf"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/terraform/validate.sh' && parse_arguments --changed-only && echo \"\${TARGET_DIRS[*]}\""
    [ "$status" -eq 0 ]
    [ "$output" = "m2" ]
}

@test "resolve_changed_module_dirs maps files to the nearest directory with tf files and drops nested modules" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${repo}/m1/sub" "${repo}/m2/inner" "${repo}/m3/inner" "${repo}/env/prod"
    touch "${repo}/m1/main.tf" "${repo}/m2/main.tf" "${repo}/m2/inner/main.tf" "${repo}/m3/inner/main.tf" "${repo}/env/prod/variables.tf"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/terraform/validate.sh' && resolve_changed_module_dirs m1/sub/x.tfvars m1/vars.tfvars m2/inner/a.tf m2/b.tf m3/inner/c.tf env/prod/terraform.tfvars 2>/dev/null"
    [ "$status" -eq 0 ]
    [ "$output" = $'env/prod\nm1\nm2\nm3/inner' ]
}

@test "resolve_changed_module_dirs returns . when the current directory is the module" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${repo}/m1" "${repo}/loose"
    touch "${repo}/main.tf" "${repo}/m1/main.tf"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/terraform/validate.sh' && resolve_changed_module_dirs main.tf m1/a.tf loose/l.hcl 2>/dev/null"
    [ "$status" -eq 0 ]
    [ "$output" = "." ]
}

@test "resolve_changed_module_dirs skips files with no module above them" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${repo}/loose"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/terraform/validate.sh' && resolve_changed_module_dirs loose/l.hcl 2>/dev/null"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "resolve_changed_module_dirs selects the nearest surviving ancestor module for a removed directory" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    mkdir -p "${repo}/m1"
    touch "${repo}/m1/main.tf"
    run bash -c "cd '${repo}' && source '$(bats_workspace_root)/scripts/terraform/validate.sh' && resolve_changed_module_dirs m1/removed.tf m1/gone/main.tf 2>/dev/null"
    [ "$status" -eq 0 ]
    [ "$output" = "m1" ]
}

@test "--changed-only fails for a target directory that does not exist" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    echo x > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    run bash -c "cd '${repo}' && '$(bats_workspace_root)/scripts/terraform/validate.sh' --changed-only no/such/dir"
    [ "$status" -ne 0 ]
    [[ $output == *"Target directory does not exist"* ]]
}

@test "-q discards stdout and keeps the VALIDATION_RESULT block on stderr" {
    local repo="${BATS_TEST_TMPDIR}/repo"
    bats_git_fresh_repo "${repo}"
    echo 'x' > "${repo}/readme.md"
    bats_git_commit "${repo}" init
    run bash -c "cd '${repo}' && '$(bats_workspace_root)/scripts/terraform/validate.sh' -q --changed-only 2>/dev/null"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
    run bash -c "cd '${repo}' && '$(bats_workspace_root)/scripts/terraform/validate.sh' -q --changed-only 2>&1 >/dev/null"
    [ "$status" -eq 0 ]
    [[ $output == *"VALIDATION_RESULT tool=terraform status=PASS"* ]]
}

@test "-q combined with -v is rejected" {
    run bash "$(bats_workspace_root)/scripts/terraform/validate.sh" -q -v
    [ "$status" -ne 0 ]
    [[ $output == *"--quiet and --verbose cannot be combined"* ]]
}

@test "parse_arguments accepts an existing directory and file without --changed-only" {
    mkdir -p "${BATS_TEST_TMPDIR}/ok"
    : > "${BATS_TEST_TMPDIR}/ok/main.tf"
    parse_arguments "${BATS_TEST_TMPDIR}/ok" "${BATS_TEST_TMPDIR}/ok/main.tf"
    [ "${#TARGET_DIRS[@]}" -eq 2 ]
}

@test "parse_arguments fails for a missing path without --changed-only" {
    run bash "$(bats_workspace_root)/scripts/terraform/validate.sh" "${BATS_TEST_TMPDIR}/typo"
    [ "$status" -ne 0 ]
    [[ $output == *"Target directory does not exist: ${BATS_TEST_TMPDIR}/typo"* ]]
}
