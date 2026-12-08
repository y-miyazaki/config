#!/usr/bin/env bats

# Tests for .github/actions/ecs-definitions-scan/lib/scan.sh
#
# Use cases:
# - ecspresso directories become a sorted service matrix of name and path
# - a missing ecspresso base directory or a base directory without the config fails
# - scheduled tasks are optional: an empty or missing base directory yields an empty matrix and has_scheduled_tasks=false
# - directory names with quotes are JSON escaped
# - ecschedule directories become the scheduled task matrix and set has_scheduled_tasks=true
# - config files deeper than two levels are ignored

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

SCAN_SH="$(bats_workspace_root)/.github/actions/ecs-definitions-scan/lib/scan.sh"

setup() {
    export WORK="${BATS_TEST_TMPDIR}/repo"
    export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github_output"
    export SCAN_SH
    mkdir -p "${WORK}"
    : > "${GITHUB_OUTPUT}"
}

# make_config <dir> <file>: create an empty config file, creating parent directories
make_config() {
    mkdir -p "${WORK}/$1"
    : > "${WORK}/$1/$2"
}

# run_scan <ecspresso_dir> <ecschedule_dir>: run scan.sh from the repo root with fixed config names
run_scan() {
    run bash -c 'cd "${WORK}" && ECSPRESSO_BASE_DIR="$1" ECSPRESSO_CONFIG=ecspresso.jsonnet ECSCHEDULE_BASE_DIR="$2" ECSCHEDULE_CONFIG=ecschedule.yaml bash "${SCAN_SH}"' _ "$1" "${2:-}"
}

@test "a base directory without the config fails" {
    mkdir -p "${WORK}/svc"
    run_scan svc
    [ "${status}" -eq 1 ]
    [[ ${output} == *"No ecspresso.jsonnet found in svc"* ]]
}

@test "a missing ecschedule base directory yields an empty scheduled task matrix" {
    make_config svc/api ecspresso.jsonnet
    run_scan svc nodir
    [ "${status}" -eq 0 ]
    grep -qxF 'has_scheduled_tasks=false' "${GITHUB_OUTPUT}"
    grep -qxF 'scheduled_task_matrix=[]' "${GITHUB_OUTPUT}"
}

@test "a missing ecspresso base directory fails" {
    run_scan missing
    [ "${status}" -eq 1 ]
    [[ ${output} == *"ecspresso base directory 'missing' does not exist"* ]]
}

@test "config files deeper than two levels are ignored" {
    make_config svc/api ecspresso.jsonnet
    make_config svc/a/b ecspresso.jsonnet
    run_scan svc
    [ "${status}" -eq 0 ]
    grep -qxF 'service_matrix=[{"name":"api","path":"svc/api"}]' "${GITHUB_OUTPUT}"
}

@test "ecschedule directories become the scheduled task matrix" {
    make_config svc/api ecspresso.jsonnet
    make_config jobs/nightly ecschedule.yaml
    run_scan svc jobs
    [ "${status}" -eq 0 ]
    grep -qxF 'has_scheduled_tasks=true' "${GITHUB_OUTPUT}"
    grep -qxF 'scheduled_task_matrix=[{"name":"nightly","path":"jobs/nightly"}]' "${GITHUB_OUTPUT}"
}

@test "ecspresso directories become a sorted service matrix" {
    make_config svc/web ecspresso.jsonnet
    make_config svc/api ecspresso.jsonnet
    run_scan svc
    [ "${status}" -eq 0 ]
    grep -qxF 'service_matrix=[{"name":"api","path":"svc/api"},{"name":"web","path":"svc/web"}]' "${GITHUB_OUTPUT}"
}

@test "names with quotes are JSON escaped" {
    make_config 'svc/a"b' ecspresso.jsonnet
    run_scan svc
    [ "${status}" -eq 0 ]
    grep -qxF 'service_matrix=[{"name":"a\"b","path":"svc/a\"b"}]' "${GITHUB_OUTPUT}"
}

@test "scheduled tasks are optional" {
    make_config svc/api ecspresso.jsonnet
    run_scan svc
    [ "${status}" -eq 0 ]
    grep -qxF 'has_scheduled_tasks=false' "${GITHUB_OUTPUT}"
    grep -qxF 'scheduled_task_matrix=[]' "${GITHUB_OUTPUT}"
}
