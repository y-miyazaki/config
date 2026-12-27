#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/repo-maintenance/.apm/skills/ci-sweeper/scripts/update_run_ledger.sh

# Use cases:
# - update_run_ledger defaults ledger to .loop/state-ci-sweeper-run-ledger.json
# - update_run_ledger resolves head_sha from TARGET_JSON head_sha field
# - update_run_ledger resolves fields from TARGET_JSON env
# - update_run_ledger writes a new ledger entry
# - update_run_ledger increments reject_count on rejected outcome
# - update_run_ledger exits 0 when run-id is omitted
# - update_run_ledger maps legacy outcomes to their new names
# - update_run_ledger records pr_pushed
# - update_run_ledger exits 0 on corrupt ledger file
# - update_run_ledger preserves unrelated run entries
# - update_run_ledger prunes entries older than seven days

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

LEDGER_SCRIPT="$(apm_skill_script_path ci-sweeper update_run_ledger.sh)"

setup() {
    LEDGER_FILE="${BATS_TEST_TMPDIR}/.loop/ledger.json"
    mkdir -p "${BATS_TEST_TMPDIR}/.loop"
    printf '%s' '{"runs":{}}' > "${LEDGER_FILE}"
    export CI_SWEEPER_LEDGER_FILE=".loop/ledger.json"
}

# Run the script in the test's own directory; it accepts only a relative ledger path under .loop/
run_ledger() {
    run bash -c 'cd "$1" && shift && bash "$@"' _ "${BATS_TEST_TMPDIR}" "${LEDGER_SCRIPT}" "$@"
}

@test "update_run_ledger defaults ledger to .loop/state-ci-sweeper-run-ledger.json" {
    local repo="${BATS_TEST_TMPDIR}/default-ledger-repo"
    mkdir -p "${repo}"
    run bash -c 'cd "$1" && git init -q . && env -u CI_SWEEPER_LEDGER_FILE OUTCOME=rejected bash "$2" --run-id 321 --workflow ci-go --head-sha abc1234' _ "${repo}" "${LEDGER_SCRIPT}"
    [ "$status" -eq 0 ]
    [ -f "${repo}/.loop/state-ci-sweeper-run-ledger.json" ]
    [ ! -f "${repo}/ci-sweeper-run-ledger.json" ]
    run jq -e '.runs["321"].outcome == "rejected"' "${repo}/.loop/state-ci-sweeper-run-ledger.json"
    [ "$status" -eq 0 ]
}

@test "update_run_ledger resolves head_sha from TARGET_JSON head_sha field" {
    export TARGET_JSON='{"workflow_run_id":"789","workflow_name":"ci-markdown","head_sha":"cafebabe","from":{"ref":"deadbeef"}}'
    export OUTCOME="watch"
    run_ledger
    [ "$status" -eq 0 ]
    run jq -e '.runs["789"].head_sha == "cafebabe"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
    run jq -e '.runs["789"].outcome == "watch"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
    unset TARGET_JSON OUTCOME
}

@test "update_run_ledger resolves fields from TARGET_JSON env" {
    export TARGET_JSON='{"workflow_run_id":"789","workflow_name":"ci-markdown","from":{"ref":"deadbeef"}}'
    export OUTCOME="pr_created"
    run_ledger
    [ "$status" -eq 0 ]
    run jq -e '.runs["789"].outcome == "pr_created"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
    run jq -e '.runs["789"].head_sha == "deadbeef"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
    unset TARGET_JSON OUTCOME
}

@test "update_run_ledger writes a new ledger entry" {
    run_ledger \
        --run-id 123 \
        --workflow ci-markdown \
        --head-sha abc1234 \
        --outcome pr_created \
        --loop-run-id 999
    [ "$status" -eq 0 ]
    run jq -e '.runs["123"].outcome == "pr_created"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
    run jq -e '.runs["123"].workflow_name == "ci-markdown"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
    run jq -e '.runs["123"].loop_run_id == "999"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
}

@test "update_run_ledger increments reject_count on rejected outcome" {
    printf '%s' '{"runs":{"456":{"outcome":"rejected","reject_count":1,"updated_at":"2026-07-10T00:00:00Z"}}}' > "${LEDGER_FILE}"
    run_ledger \
        --run-id 456 \
        --workflow ci-go \
        --head-sha def5678 \
        --outcome rejected
    [ "$status" -eq 0 ]
    run jq -e '.runs["456"].reject_count == 2' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
}

@test "update_run_ledger exits 0 when run-id is omitted" {
    run_ledger \
        --workflow ci-markdown \
        --head-sha abc1234 \
        --outcome unchanged
    [ "$status" -eq 0 ]
    [[ $output == *"No workflow run id"* ]]
}

@test "update_run_ledger exits 0 on corrupt ledger file" {
    printf '%s' 'not json' > "${LEDGER_FILE}"
    run_ledger \
        --run-id 999 \
        --workflow test \
        --head-sha abc \
        --outcome rejected
    [ "$status" -eq 0 ]
    [[ $output == *"Failed to update ledger"* ]]
}

@test "update_run_ledger preserves unrelated run entries" {
    local recent
    recent="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    jq -nc --arg updated_at "${recent}" \
        '{runs:{"111":{outcome:"pr_created",reject_count:0,updated_at:$updated_at,workflow_name:"ci-shell"}}}' \
        > "${LEDGER_FILE}"
    run_ledger \
        --run-id 222 \
        --workflow ci-markdown \
        --head-sha abc1234 \
        --outcome unchanged
    [ "$status" -eq 0 ]
    run jq -e '.runs["111"].workflow_name == "ci-shell"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
    run jq -e '.runs["222"].outcome == "unchanged"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
}

@test "update_run_ledger prunes entries older than thirty days" {
    local recent eight_days_ago
    recent="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
    eight_days_ago="$(date -u -d '8 days ago' +"%Y-%m-%dT%H:%M:%SZ" 2> /dev/null || date -u -v-8d +"%Y-%m-%dT%H:%M:%SZ")"
    jq -nc --arg recent "${recent}" --arg mid "${eight_days_ago}" \
        '{runs:{
            "old":{outcome:"watch",reject_count:0,updated_at:"2020-01-01T00:00:00Z",workflow_name:"ci-old"},
            "mid":{outcome:"rejected",reject_count:1,updated_at:$mid,workflow_name:"ci-mid"},
            "keep":{outcome:"watch",reject_count:0,updated_at:$recent,workflow_name:"ci-keep"}
        }}' > "${LEDGER_FILE}"
    run_ledger \
        --run-id 333 \
        --workflow ci-markdown \
        --head-sha abc1234 \
        --outcome watch
    [ "$status" -eq 0 ]
    # 8-day-old kept under 30-day TTL (would have been dropped under old 7-day rule)
    run jq -e '
      (.runs|has("old")|not)
      and .runs.mid.workflow_name == "ci-mid"
      and .runs.keep.workflow_name == "ci-keep"
      and .runs["333"].outcome == "watch"
    ' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
}

@test "update_run_ledger maps legacy outcomes to their new names" {
    local legacy expected
    for pair in "pr-created:pr_created" "no-action:unchanged" "no-changes:unchanged"; do
        legacy="${pair%%:*}"
        expected="${pair##*:}"
        rm -f "${LEDGER_FILE}"
        run_ledger --run-id 321 --workflow ci-markdown --head-sha abc1234 --outcome "${legacy}"
        [ "$status" -eq 0 ]
        run jq -e --arg expected "${expected}" '.runs["321"].outcome == $expected' "${LEDGER_FILE}"
        [ "$status" -eq 0 ]
    done
}

@test "update_run_ledger records pr_pushed" {
    run_ledger --run-id 654 --workflow ci-markdown --head-sha abc1234 --outcome pr_pushed
    [ "$status" -eq 0 ]
    run jq -e '.runs["654"].outcome == "pr_pushed"' "${LEDGER_FILE}"
    [ "$status" -eq 0 ]
}
