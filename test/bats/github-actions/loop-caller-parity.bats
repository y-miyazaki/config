#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2143

# Tests for .github/workflows/ci-loop-caller.yaml, .github/workflows/ci-loop-agent.yaml
#
# Use cases:
# - Both callers share platform wiring; finalize hops live in ci-loop-agent (finalize-l1 / finalize-l2)
# - Callers declare delivery and level as required with no default
# - agent-l1 holds no issues write and hands the agent's message to finalize-l1 as message_json
# - jobs that hold a write token (both detect jobs, both record-skip jobs, finalize-l1, finalize-l2) check out the trusted state branch on PR events
# - agent jobs hold only read GitHub permissions and no App or GH_TOKEN secret; agent-l2 hands the branch to finalize-l2 as a bundle artifact
# - finalize-l1 runs loop-finalize (empty current_sha and branch) with issues write, warns on a missing message, and logs the loop-finalize outcome and failure stage
# - finalize-l2 holds issues write; both reusables pass finalize_script and finalize_label_allowlist to detect and ci-loop-agent
# - target_json is required at every level
# - No workflow step edits a message a loop already posted (no Append Loop Meta step)
# - No loop-finalize step or lib/loop script edits a posted comment or review
# - Callers pass the detect outputs delivery and pr_auto_merge straight through (no auto_merge or finalize_enabled expression)
# - ci-loop-agent derives the handoff key, checkout ref and base from target_json and fails closed when it is empty
# - both finalize jobs notify the target (a PR, or the Issue or PR of an entity target) through loop-notify-pr
# - finalize-l2 always runs loop-finalize; loop-run-log receives state_branch with no fallback expression; run-log and notify read loop-finalize outputs with empty-value defaults only
# - Every with: key on a pinned loop action or ci-loop-agent call is a declared input of the local definition, and every required input is passed
# - No pre-rename input or env name remains in the three reusable workflows
# - Committed .loop state files match the on-loop callers
# - Every dogfood on-loop caller passes only declared inputs and every required input of the local reusable it calls
# - Every example loop caller (example/on-ci-loop-caller*.yaml) passes only declared inputs and every required input of the reusable it calls
# - loop-budget.json caps every dogfood loop until the pinned loop-detect takes the cost cap from the caller
# - The daily caps have a default in ci-loop-caller only; loop-detect declares none
# - Dogfood callers declare delivery and level per the migration table, pass the level-dependent inputs only on L2+, and repeat no default
# - github-pr-revise watches only its scoped PR head and offers delivery pr_push or pr_create on manual dispatch
# - on-loop-state-promote passes state_branch main and only declared loop-state-promote inputs
# - Dogfood callers declare every command rule their skill needs; host .claude/settings.json allow rules are never active in CI
# - reusable agent_tool_allowlist descriptions state host allow rules are not applied
# - detect_items is an optional branch-caller boolean (default false) that reaches loop-detect as DETECT_ITEMS
# - target_scope defaults to branch, reaches loop-detect, and every on-loop caller that sets it sets entity
# - every on-loop caller that allows a skill validate.sh denies the maker Edit on .claude/skills
# - callers that read untrusted text allow no repository script
# - every on-loop caller of ci-loop-caller grants at least the permissions the reusable jobs declare
# - every on-loop fix caller with a ** allowlist denies .github actions, workflows and mise configs
# - the mise entries of the ** allowlist callers match every mise config location and no ordinary file
# - every on-loop fix job whose allowlist reaches a hook package denies it (boundary violation)

bats_require_minimum_version 1.5.0

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    BRANCH_CALLER="${ROOT}/.github/workflows/ci-loop-caller.yaml"
    AGENT="${ROOT}/.github/workflows/ci-loop-agent.yaml"
    ACTIONS_DIR="${ROOT}/.github/actions"
}

# job_block FILE JOB: print the job's lines (header through the line before the next job)
job_block() {
    awk -v job="$2" '
        $0 == "  " job ":" {f=1; print; next}
        f && /^  [a-zA-Z0-9_-]+:/ {exit}
        f && /^[a-z]/ {exit}
        f
    ' "$1"
}

# job_if_block FILE JOB: print the job-level if: expression lines
job_if_block() {
    job_block "$1" "$2" | awk '
        /^    if:/ {print; grabbing=1; next}
        grabbing {
            if ($0 ~ /^    [a-z]/) {exit}
            print
        }
    '
}

# step_block NAME: from stdin job text, print the step named NAME
step_block() {
    awk -v name="$1" '
        $0 == "      - name: " name {f=1; print; next}
        f && /^      - name:/ {exit}
        f
    '
}

# steps_using FILE ACTION: print each step that uses the pinned ACTION, NUL-terminated
steps_using() {
    awk -v needle="/.github/actions/$2@" '
        function emit() { if (buf != "" && index(buf, needle) > 0) printf "%s%c", buf, 0; buf="" }
        /^      - name:/ {emit(); buf=$0 "\n"; next}
        /^  [a-zA-Z0-9_-]+:$/ {emit(); next}
        buf != "" {buf = buf $0 "\n"}
        END {emit()}
    ' "$1"
}

# run_script: from stdin step text, print the run: | body with step indentation removed
run_script() {
    awk '
        /^        run: \|/ {f=1; next}
        f && /^          / {sub(/^          /, ""); print; next}
        f && /^$/ {print; next}
        f {exit}
    '
}

# input_block FILE NAME: print the workflow_call input definition lines for NAME
input_block() {
    awk -v name="$2" '
        /^    inputs:/ {in_inputs=1; next}
        in_inputs && /^    [a-z]/ {exit}
        in_inputs && $0 == "      " name ":" {f=1; next}
        f && /^      [a-zA-Z0-9_]+:/ {exit}
        f
    ' "$1"
}

# workflow_inputs FILE: print declared workflow_call input names
workflow_inputs() {
    awk '
        /^    inputs:/ {in_inputs=1; next}
        in_inputs && /^    [a-z]/ {exit}
        in_inputs && /^      [a-zA-Z0-9_]+:/ {k=$1; sub(/:$/, "", k); print k}
    ' "$1"
}

# workflow_required_inputs FILE: print workflow_call input names with required: true
workflow_required_inputs() {
    awk '
        function emit() { if (k != "" && req == "true") print k; k=""; req="" }
        /^    inputs:/ {in_inputs=1; next}
        in_inputs && /^    [a-z]/ {emit(); exit}
        in_inputs && /^      [a-zA-Z0-9_]+:/ {emit(); k=$1; sub(/:$/, "", k); next}
        in_inputs && /^        required:/ {req=$2}
        END {emit()}
    ' "$1"
}

# action_inputs ACTION: print declared input names of the local ACTION/action.yml
action_inputs() {
    awk '
        /^inputs:/ {f=1; next}
        f && /^[a-z]/ {exit}
        f && /^  [a-zA-Z0-9_]+:/ {k=$1; sub(/:$/, "", k); print k}
    ' "${ACTIONS_DIR}/$1/action.yml"
}

# action_required_inputs ACTION: print input names with required: true in the local action.yml
action_required_inputs() {
    awk '
        function emit() { if (k != "" && req == "true") print k; k=""; req="" }
        /^inputs:/ {f=1; next}
        f && /^[a-z]/ {emit(); exit}
        f && /^  [a-zA-Z0-9_]+:/ {emit(); k=$1; sub(/:$/, "", k); next}
        f && /^    required:/ {req=$2}
        END {emit()}
    ' "${ACTIONS_DIR}/$1/action.yml"
}

# pinned_action_steps FILE: print "ACTION<TAB> key1 key2 ..." for every step that uses a pinned config action
pinned_action_steps() {
    awk '
        function emit() { if (act != "") print act "\t" keys; act=""; keys=""; inwith=0 }
        /^      - name:/ {emit(); next}
        /^  [a-zA-Z0-9_-]+:$/ {emit(); next}
        /^        uses: y-miyazaki\/config\/\.github\/actions\// {
            a=$2; sub(/^y-miyazaki\/config\/\.github\/actions\//, "", a); sub(/@.*/, "", a); act=a; next
        }
        /^        with:/ {inwith=1; next}
        inwith && /^          [a-zA-Z0-9_]+:/ {k=$1; sub(/:$/, "", k); keys = keys " " k; next}
        inwith && /^        [a-z-]/ {inwith=0}
        END {emit()}
    ' "$1"
}

# agent_call_with_keys FILE: print the with: keys of the job that calls ci-loop-agent.yaml
agent_call_with_keys() {
    awk '
        /^    uses: y-miyazaki\/config\/\.github\/workflows\/ci-loop-agent\.yaml@/ {f=1; next}
        f && /^    with:/ {inwith=1; next}
        inwith && /^      [a-zA-Z0-9_]+:/ {k=$1; sub(/:$/, "", k); print k; next}
        inwith && /^    [a-z]/ {exit}
        f && /^  [a-zA-Z0-9_-]+:$/ {exit}
    ' "$1"
}

# dogfood_reusable FILE: print the repository-relative reusable workflow path the dogfood caller FILE calls (remote form)
dogfood_reusable() {
    awk '/^    uses: y-miyazaki\/config\/\.github\/workflows\/ci-loop-caller/ {sub(/^    uses: y-miyazaki\/config\//, ""); sub(/@.*/, ""); print; exit}' "$1"
}

# dogfood_with FILE: print the "key: value" lines of the dogfood caller's job-level with: block
dogfood_with() {
    awk '
        /^    uses: y-miyazaki\/config\/\.github\/workflows\/ci-loop-caller/ {f=1; next}
        f && /^    with:/ {inwith=1; next}
        inwith && /^      [a-zA-Z0-9_]+:/ {sub(/^      /, ""); print; next}
        inwith && /^    [a-z]/ {exit}
    ' "$1"
}

# dogfood_value FILE KEY: print the single-line with: value of KEY in the dogfood caller FILE
dogfood_value() {
    dogfood_with "$1" | awk -v key="$2" 'index($0, key ": ") == 1 {print substr($0, length(key) + 3); exit}'
}

@test ".loop JSON files are state-*, loop-budget, or allowlisted sidecars" {
    local f base
    for f in "${ROOT}"/.loop/*.json; do
        base="$(basename "${f}")"
        case "${base}" in
            state-*.json | loop-budget.json) continue ;;
            *)
                echo "unexpected ${f}" >&2
                return 1
                ;;
        esac
    done
}

# Remove this test together with the file: the pinned loop-detect still takes the cost cap only from it.
@test ".loop/loop-budget.json caps runs and cost for every dogfood loop" {
    local wf name
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        [[ -n "$(dogfood_reusable "${wf}")" ]] || continue
        name="$(dogfood_value "${wf}" loop_name)"
        [[ -n ${name} ]]
        if ! jq -e --arg loop "${name}" '.loops[$loop] | (.max_runs_per_day > 0) and (.max_cost_usd_per_day > 0)' \
            "${ROOT}/.loop/loop-budget.json" > /dev/null; then
            echo "${name}: no run and cost cap in loop-budget.json" >&2
            return 1
        fi
    done
}

@test "agent jobs hold no write credentials" {
    local job block perms expected tokens count
    for job in agent-l1 agent-l2; do
        block="$(job_block "${AGENT}" "${job}")"
        [[ -n ${block} ]]
        if grep -nF -e loop-resolve-push-token -e secrets.BOT_APP_ -e secrets.GH_TOKEN -e resolve_github_token <<< "${block}"; then
            echo "${job} still resolves or references a write credential" >&2
            return 1
        fi
        perms="$(awk '/^    permissions:/ {f=1; next} f && /^    [a-z]/ {exit} f' <<< "${block}" | grep -E '^      [a-z-]+: ')"
        expected="$(printf '%s\n' \
            '      contents: read' \
            '      copilot-requests: write # zizmor: ignore[excessive-permissions]' \
            '      issues: read' \
            '      pull-requests: read')"
        [[ ${job} == agent-l2 ]] && expected="$(printf '%s\n%s' '      actions: read' "${expected}")"
        [ "${perms}" = "${expected}" ]
        tokens="$(grep -E '^ +github_token:' <<< "${block}")"
        # Literal GitHub Actions expression; do not expand.
        # shellcheck disable=SC2016
        if grep -vxF '          github_token: ${{ github.token }}' <<< "${tokens}"; then
            echo "${job} passes a github_token other than github.token" >&2
            return 1
        fi
        count="$(grep -c . <<< "${tokens}")"
        if [[ ${job} == agent-l1 ]]; then
            [ "${count}" -eq 1 ]
        else
            [ "${count}" -eq 2 ]
        fi
    done
}

@test "agent-l1 has no issues write and exposes message_json without comment inputs" {
    local block
    block="$(job_block "${AGENT}" agent-l1)"
    [[ -n ${block} ]]
    if grep -nE 'issues: write|comment_handoff_key|comment_marker|output_file' <<< "${block}"; then
        return 1
    fi
    # Literal GitHub Actions expression; do not expand.
    # shellcheck disable=SC2016
    grep -qF 'message_json: ${{ steps.agent.outputs.message_json }}' <<< "${block}"
}

@test "no workflow step edits a message a loop already posted" {
    if grep -n 'Append Loop Meta\|append_pr_review_meta' "${AGENT}" "${ROOT}"/.github/workflows/*.yaml; then
        return 1
    fi
}

@test "agent-l1 exposes usage_json and finalize-l1 passes it to run-log" {
    grep -A25 '^  agent-l1:' "${AGENT}" | grep -q 'usage_json:'
    grep -A72 '^  finalize-l1:' "${AGENT}" | grep -q "needs.agent-l1.outputs.usage_json"
}

@test "agent-l2 parse target derives key, ref and base from an integration target_json" {
    local script out
    script="$(job_block "${AGENT}" agent-l2 | step_block 'Parse Target' | run_script)"
    [[ -n ${script} ]]
    out="${BATS_TEST_TMPDIR}/github_output"
    : > "${out}"
    run env GITHUB_OUTPUT="${out}" GITHUB_RUN_ATTEMPT=1 \
        TARGET_JSON='{"key":"integration:main","mode":"integration","from":{"branch":"main","ref":"abc123"},"to":{"branch":"main"}}' \
        bash -c "${script}"
    [ "$status" -eq 0 ]
    [ "$(cat "${out}")" = "$(printf '%s\n' base_branch=main bundle_artifact_name=loop-agent-bundle-1-138c728d71ab409c from_branch=main from_ref=abc123 key=integration:main)" ]
}

@test "agent-l2 parse target fails when target_json is empty, invalid, or lacks a key" {
    local script out target_json
    script="$(job_block "${AGENT}" agent-l2 | step_block 'Parse Target' | run_script)"
    [[ -n ${script} ]]
    out="${BATS_TEST_TMPDIR}/github_output"
    for target_json in '' 'not-json' '{"from":{"branch":"main","ref":"abc"},"to":{"branch":"main"}}'; do
        : > "${out}"
        run env GITHUB_OUTPUT="${out}" GITHUB_RUN_ATTEMPT=1 TARGET_JSON="${target_json}" bash -c "${script}"
        [ "$status" -ne 0 ]
        [ ! -s "${out}" ]
    done
}

@test "agent-l2 parse target has no base_branch fallback" {
    local block
    block="$(job_block "${AGENT}" agent-l2 | step_block 'Parse Target')"
    [[ -n ${block} ]]
    if grep -qF -e BASE_BRANCH -e inputs.base_branch -e integration: <<< "${block}"; then
        return 1
    fi
}

@test "agent-l2 parse target uses base.branch for a pull_request target" {
    local script out
    script="$(job_block "${AGENT}" agent-l2 | step_block 'Parse Target' | run_script)"
    out="${BATS_TEST_TMPDIR}/github_output"
    : > "${out}"
    run env GITHUB_OUTPUT="${out}" GITHUB_RUN_ATTEMPT=1 \
        TARGET_JSON='{"key":"pull_request:7","mode":"pull_request","base":{"branch":"main"},"from":{"branch":"feat","ref":"def456"},"to":{"branch":"feat","pr_number":7}}' \
        bash -c "${script}"
    [ "$status" -eq 0 ]
    [ "$(cat "${out}")" = "$(printf '%s\n' base_branch=main bundle_artifact_name=loop-agent-bundle-1-d4cedacd722526b8 from_branch=feat from_ref=def456 key=pull_request:7)" ]
}

@test "agent-l2 uploads the bundle without overwrite" {
    local step expected
    # Drop the blank and comment lines that step_block carries over from the next step.
    step="$(job_block "${AGENT}" agent-l2 | step_block 'Upload Agent Bundle' | grep -vE '^ *(#|$)')"
    [[ -n ${step} ]]
    # Literal GitHub Actions expressions; do not expand.
    # shellcheck disable=SC2016
    expected="$(printf '%s\n' \
        '      - name: Upload Agent Bundle' \
        "        if: steps.execute.outputs.has_changes == 'true'" \
        '        uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2' \
        '        with:' \
        '          if-no-files-found: error' \
        '          name: ${{ steps.target.outputs.bundle_artifact_name }}' \
        '          path: ${{ steps.execute.outputs.bundle_file }}' \
        '          retention-days: 1')"
    [ "${step}" = "${expected}" ]
    if grep -n 'overwrite' <<< "${step}"; then
        return 1
    fi
}

@test "both callers pass delivery and pr_auto_merge from detect outputs unchanged" {
    local caller
    caller="${BRANCH_CALLER}"
    # Literal GitHub Actions expressions; do not expand.
    # shellcheck disable=SC2016
    grep -qxF '      delivery: ${{ steps.detect.outputs.delivery }}' "${caller}"
    # shellcheck disable=SC2016
    grep -qxF '      pr_auto_merge: ${{ steps.detect.outputs.pr_auto_merge }}' "${caller}"
    # shellcheck disable=SC2016
    grep -qxF '      delivery: ${{ needs.detect.outputs.delivery }}' "${caller}"
    # shellcheck disable=SC2016
    grep -qxF '      pr_auto_merge: ${{ needs.detect.outputs.pr_auto_merge }}' "${caller}"
}

@test "both callers pass pr_draft into ci-loop-agent" {
    # Literal GitHub Actions expression; do not expand.
    # shellcheck disable=SC2016
    grep -qF 'pr_draft: ${{ inputs.pr_draft }}' "${BRANCH_CALLER}"
}

@test "both callers record every non-run, not just two skip reasons" {
    # record-skip used to enumerate circuit_breaker and budget, which silently
    # dropped no_changes from the run log. Both callers now gate on should_run
    # alone so a quiet tick is distinguishable from a loop that never started.
    local caller
    caller="${BRANCH_CALLER}"
    grep -A6 'record-skip:' "${caller}" | grep -qF "needs.detect.outputs.should_run == 'false'"
    if grep -A6 'record-skip:' "${caller}" | grep -q "skip_reason == '"; then
        return 1
    fi
}

@test "finalize-l2 takes the bundle artifact name from agent-l2 so a re-run attempt cannot change it" {
    local script out
    script="$(job_block "${AGENT}" agent-l2 | step_block 'Parse Target' | run_script)"
    [[ -n ${script} ]]
    out="${BATS_TEST_TMPDIR}/github_output"
    : > "${out}"
    run env GITHUB_OUTPUT="${out}" GITHUB_RUN_ATTEMPT=2 \
        TARGET_JSON='{"key":"pull_request:7","mode":"pull_request","base":{"branch":"main"},"from":{"branch":"feat","ref":"def456"},"to":{"branch":"feat","pr_number":7}}' \
        bash -c "${script}"
    [ "$status" -eq 0 ]
    grep -qxF 'bundle_artifact_name=loop-agent-bundle-2-d4cedacd722526b8' "${out}"
    # agent-l2 publishes the name as a job output; finalize-l2 computes none of its own.
    job_block "${AGENT}" agent-l2 | grep -qF 'bundle_artifact_name: ${{ steps.target.outputs.bundle_artifact_name }}'
    if job_block "${AGENT}" finalize-l2 | step_block 'Parse Target' | grep -q 'bundle_artifact_name\|GITHUB_RUN_ATTEMPT'; then
        return 1
    fi
}

@test "jobs that hold a write token check out the trusted state branch on PR events" {
    local expected
    expected="ref: \${{ startsWith(github.event_name, 'pull_request') && inputs.state_branch || '' }}"
    job_block "${BRANCH_CALLER}" detect | grep -qF "${expected}"
    job_block "${AGENT}" finalize-l1 | grep -qF "${expected}"
    job_block "${AGENT}" finalize-l2 | grep -qF "${expected}"
    job_block "${BRANCH_CALLER}" record-skip | grep -qF "${expected}"
    # Exactly four pins: the read-only agent jobs keep the event ref the maker edits.
    [ "$(grep -c "${expected}" "${BRANCH_CALLER}" "${AGENT}" | awk -F: '{s+=$2} END {print s}')" -eq 4 ]
}

@test "both reusables pass finalize_script and finalize_label_allowlist to detect and to ci-loop-agent" {
    local caller detect execute key
    caller="${BRANCH_CALLER}"
    input_block "${caller}" finalize_label_allowlist | grep -qF 'default: ""'
    detect="$(job_block "${caller}" detect | step_block 'Detect Loop Work')"
    execute="$(job_block "${caller}" execute)"
    for key in finalize_label_allowlist finalize_script; do
        grep -qxF "          ${key}: \${{ inputs.${key} }}" <<< "${detect}"
        grep -qxF "      ${key}: \${{ inputs.${key} }}" <<< "${execute}"
    done
    input_block "${AGENT}" finalize_label_allowlist | grep -qF 'default: ""'
}

@test "branch execute waits for ack-trigger success or skip" {
    grep -A6 '^  execute:' "${BRANCH_CALLER}" | grep -q 'needs.ack-trigger.result'
    grep -A8 '^  execute:' "${BRANCH_CALLER}" | grep -q 'ack-trigger'
}

@test "callers carry no auto_merge expression and no finalize_enabled" {
    local caller line
    local -a lines
    caller="${BRANCH_CALLER}"
    if grep -q 'finalize_enabled' "${caller}"; then
        echo "finalize_enabled in ${caller}" >&2
        return 1
    fi
    mapfile -t lines < <(grep 'auto_merge' "${caller}")
    [ "${#lines[@]}" -eq 2 ]
    for line in "${lines[@]}"; do
        # Literal GitHub Actions expressions; do not expand.
        # shellcheck disable=SC2016
        case "${line}" in
            '      pr_auto_merge: ${{ steps.detect.outputs.pr_auto_merge }}' | \
                '      pr_auto_merge: ${{ needs.detect.outputs.pr_auto_merge }}') ;;
            *)
                echo "auto_merge expression in ${caller}: ${line}" >&2
                return 1
                ;;
        esac
    done
}

@test "callers declare delivery and level as required with no default" {
    local caller name block
    caller="${BRANCH_CALLER}"
    for name in delivery level; do
        block="$(input_block "${caller}" "${name}")"
        [[ -n ${block} ]]
        grep -qxF '        required: true' <<< "${block}"
        if grep -q '^        default:' <<< "${block}"; then
            echo "${name} has a default in ${caller}" >&2
            return 1
        fi
    done
}

@test "callers do not declare or pass removed inputs" {
    local caller name
    caller="${BRANCH_CALLER}"
    for name in may_edit git_landing_integration git_landing_pull_request dispatch_hook_token \
        finalize_enabled detect_result_json handoff_key current_sha auto_merge; do
        if grep -qE "^[[:space:]]+${name}:" "${caller}"; then
            echo "${name} in ${caller}" >&2
            return 1
        fi
    done
    if grep -qE 'target_json\.finalize|matrix\.target\.handoff_key' "${caller}"; then
        echo "removed matrix field read in ${caller}" >&2
        return 1
    fi
}

@test "callers use agent_ prefix for agent config inputs" {
    grep -q "^      agent_maker_max_turns:" "${BRANCH_CALLER}"
    grep -q "^      agent_maker_model:" "${BRANCH_CALLER}"
    grep -q "^      agent_checker_max_turns:" "${BRANCH_CALLER}"
    grep -q "^      agent_checker_model:" "${BRANCH_CALLER}"
    grep -q "^      agent_loop_max_attempts:" "${BRANCH_CALLER}"
    if grep -qE "^      (implementer_max_turns|implementer_model|verifier_max_turns|verifier_model|loop_max_attempts):" "${BRANCH_CALLER}"; then
        return 1
    fi
}

@test "callers use symmetric agent_maker_instructions and agent_checker_instructions inputs" {
    grep -q "^      agent_maker_instructions:" "${BRANCH_CALLER}"
    grep -q "^      agent_checker_instructions:" "${BRANCH_CALLER}"
    if grep -qE "^      (prompt_instructions|verifier_criteria|implementer_instructions|verifier_instructions):" "${BRANCH_CALLER}"; then
        return 1
    fi
}

@test "callers use symmetric agent_maker_skill_name and agent_checker_skill_name inputs" {
    grep -q "^      agent_maker_skill_name:" "${BRANCH_CALLER}"
    grep -q "^      agent_checker_skill_name:" "${BRANCH_CALLER}"
}

@test "ci-loop-agent call passes only declared inputs and every required input" {
    local caller key
    local -a declared required passed
    mapfile -t declared < <(workflow_inputs "${AGENT}")
    mapfile -t required < <(workflow_required_inputs "${AGENT}")
    [ "${#declared[@]}" -gt 30 ]
    [ "${#required[@]}" -ge 5 ]
    caller="${BRANCH_CALLER}"
    mapfile -t passed < <(agent_call_with_keys "${caller}")
    [ "${#passed[@]}" -gt 30 ]
    for key in "${passed[@]}"; do
        if ! printf '%s\n' "${declared[@]}" | grep -qx "${key}"; then
            echo "${caller}: ci-loop-agent has no input ${key}" >&2
            return 1
        fi
    done
    for key in "${required[@]}"; do
        if ! printf '%s\n' "${passed[@]}" | grep -qx "${key}"; then
            echo "${caller}: required ci-loop-agent input ${key} not passed" >&2
            return 1
        fi
    done
}

@test "ci-loop-agent declares delivery, level and state_branch as required with no default" {
    local name block
    for name in delivery level state_branch; do
        block="$(input_block "${AGENT}" "${name}")"
        [[ -n ${block} ]]
        grep -qxF '        required: true' <<< "${block}"
        if grep -q '^        default:' <<< "${block}"; then
            echo "${name} has a default in ci-loop-agent" >&2
            return 1
        fi
    done
}

@test "ci-loop-agent declares no inputs that target_json or delivery replace" {
    local name
    local -a declared
    mapfile -t declared < <(workflow_inputs "${AGENT}")
    [ "${#declared[@]}" -gt 30 ]
    for name in finalize_enabled detect_result_json handoff_key current_sha base_branch auto_merge state_push_branch; do
        if printf '%s\n' "${declared[@]}" | grep -qx "${name}"; then
            echo "ci-loop-agent still declares ${name}" >&2
            return 1
        fi
    done
    for name in delivery pr_auto_merge state_branch target_json; do
        printf '%s\n' "${declared[@]}" | grep -qx "${name}"
    done
}

@test "ci-loop-agent does not expose loop-execute internal prompt inputs" {
    if grep -qE '^      prompt_(verifier_|implementer_feedback|file):' "${AGENT}"; then
        return 1
    fi
    if grep -q 'prompt_verifier_' "${AGENT}"; then
        return 1
    fi
    if grep -q 'prompt_implementer_feedback' "${AGENT}"; then
        return 1
    fi
}

@test "ci-loop-agent has finalize-l1 and finalize-l2 not record-l1" {
    grep -q '^  finalize-l1:' "${AGENT}"
    grep -q '^  finalize-l2:' "${AGENT}"
    if grep -q '^  record-l1:' "${AGENT}"; then
        return 1
    fi
    if grep -q '^  finalize:' "${AGENT}"; then
        return 1
    fi
}

@test "ci-loop-agent passes agent_edit_denylist through unmodified for loop-execute to default" {
    # edit_paths_apply_platform_denylist_default (lib/loop/edit_paths.sh) coerces an
    # empty AGENT_EDIT_DENYLIST to the platform default at loop start, so the
    # reusable caller must not hardcode or coalesce a domain-specific default.
    # shellcheck disable=SC2016
    grep -qxF '          agent_edit_denylist: ${{ inputs.agent_edit_denylist }}' "${AGENT}"
    if grep -q "inputs.agent_edit_denylist != '' && inputs.agent_edit_denylist ||" "${AGENT}"; then
        return 1
    fi
}

@test "ci-loop-agent records unchanged instead of no-changes" {
    if grep -q 'no-changes' "${AGENT}"; then
        return 1
    fi
    # The unchanged default now lives in loop-finalize; the workflow keeps none.
    [ "$(grep -c "'unchanged'" "${AGENT}")" -eq 0 ]
}

@test "ci-loop-agent requires loop_name and does not guard run-log on emptiness" {
    grep -A3 '^      loop_name:' "${AGENT}" | grep -q 'required: true'
    if grep -q "inputs.loop_name != ''" "${AGENT}"; then
        return 1
    fi
}

@test "ci-loop-caller detect with block keys are alphabetically ordered" {
    mapfile -t keys < <(awk '
        /id: detect/ { after_detect=1 }
        after_detect && /^        with:/ { in_with=1; next }
        in_with && /^      - name:/ { exit }
        in_with && /^          [a-zA-Z0-9_]+:/ {
            sub(/^          /, "")
            sub(/:.*/, "")
            print
        }
    ' "${BRANCH_CALLER}")
    mapfile -t sorted < <(printf '%s\n' "${keys[@]}" | LC_ALL=C sort)
    [[ ${keys[*]} == "${sorted[*]}" ]]
}

@test "ci-loop-caller workflow_call inputs are alphabetically ordered" {
    mapfile -t keys < <(awk '
        /^    inputs:/ { in_inputs=1; next }
        in_inputs && /^    secrets:/ { exit }
        in_inputs && /^      [a-zA-Z0-9_]+:/ {
            sub(/^      /, "")
            sub(/:.*/, "")
            print
        }
    ' "${BRANCH_CALLER}")
    mapfile -t sorted < <(printf '%s\n' "${keys[@]}" | LC_ALL=C sort)
    [[ ${keys[*]} == "${sorted[*]}" ]]
}

@test "committed loop state JSON matches loop_name or allowlisted sidecars" {
    local f base name expected
    local -a extras=('state-ci-sweeper-run-ledger.json' 'state-test-gap-ledger.json')
    for f in "${ROOT}"/.loop/state-*.json; do
        base="$(basename "${f}")"
        printf '%s\n' "${extras[@]}" | grep -qx "${base}" && continue
        name="${base#state-}"
        name="${name%.json}"
        expected="${ROOT}/.github/workflows/on-loop-${name}.yaml"
        if [[ ! -f ${expected} ]]; then
            echo "orphan ${f} (no ${expected})" >&2
            return 1
        fi
        if ! awk '/^      loop_name:/{print $2; exit}' "${expected}" | grep -qx "${name}"; then
            echo "orphan ${f} (loop_name mismatch in ${expected})" >&2
            return 1
        fi
    done
}

@test "dogfood callers declare delivery and level per the migration table" {
    local wf name expected revise count=0
    # Literal GitHub Actions expression; do not expand.
    # shellcheck disable=SC2016
    revise='${{ inputs.delivery || '"'pr_push'"' }} L2'
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        [[ -n "$(dogfood_reusable "${wf}")" ]] || continue
        name="$(basename "${wf}" .yaml)"
        name="${name#on-loop-}"
        case "${name}" in
            github-pr-revise) expected="${revise}" ;;
            github-issue-triage) expected='issue_comment L1' ;;
            github-pr-review) expected='pr_review L2' ;;
            code-review) expected='issue_create L2' ;;
            changelog | ci-sweeper | docs-updater | github-issue-autofix | refactor | tech-debt | test-gap)
                expected='pr_create L2'
                ;;
            *)
                echo "unmapped dogfood caller ${wf}" >&2
                return 1
                ;;
        esac
        if [[ "$(dogfood_value "${wf}" delivery) $(dogfood_value "${wf}" level)" != "${expected}" ]]; then
            echo "${name}: want '${expected}', got '$(dogfood_value "${wf}" delivery) $(dogfood_value "${wf}" level)'" >&2
            return 1
        fi
        count=$((count + 1))
    done
    [ "${count}" -eq 11 ]
}

@test "dogfood callers pass only declared inputs and every required input of the local reusable" {
    local wf reusable key count=0
    local -a declared required passed
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        reusable="$(dogfood_reusable "${wf}")"
        [[ -n ${reusable} ]] || continue
        mapfile -t declared < <(workflow_inputs "${ROOT}/${reusable}")
        mapfile -t required < <(workflow_required_inputs "${ROOT}/${reusable}")
        mapfile -t passed < <(dogfood_with "${wf}" | sed 's/:.*//')
        [ "${#declared[@]}" -gt 30 ]
        [ "${#required[@]}" -ge 10 ]
        [ "${#passed[@]}" -gt 10 ]
        for key in "${passed[@]}"; do
            if ! printf '%s\n' "${declared[@]}" | grep -qx "${key}"; then
                echo "$(basename "${wf}"): ${reusable} has no input ${key}" >&2
                return 1
            fi
        done
        for key in "${required[@]}"; do
            if ! printf '%s\n' "${passed[@]}" | grep -qx "${key}"; then
                echo "$(basename "${wf}"): required ${reusable} input ${key} not passed" >&2
                return 1
            fi
        done
        count=$((count + 1))
    done
    [ "${count}" -eq 11 ]
}

@test "ci-loop-caller is the only place that defaults the daily caps" {
    local key action="${ROOT}/.github/actions/loop-detect/action.yml"
    for key in budget_max_cost_usd_per_day budget_max_runs_per_day; do
        input_block "${ROOT}/.github/workflows/ci-loop-caller.yaml" "${key}" | grep -qxF '        default: 10'
        grep -A1 "^  ${key}:" "${action}" | grep -qxF '    default: ""'
    done
}

@test "dogfood callers pass the level-dependent inputs only on L2 and above" {
    local wf name level key count=0
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        [[ -n "$(dogfood_reusable "${wf}")" ]] || continue
        name="$(basename "${wf}")"
        level="$(dogfood_value "${wf}" level)"
        for key in agent_edit_allowlist agent_edit_denylist agent_edit_target agent_unchanged_verdict; do
            if [[ ${level} == L1 ]] && dogfood_with "${wf}" | grep -q "^${key}:"; then
                echo "${name}: L1 caller passes ${key}" >&2
                return 1
            fi
        done
        if [[ ${level} != L1 ]]; then
            for key in agent_edit_allowlist agent_edit_target agent_unchanged_verdict; do
                if [[ -z "$(dogfood_value "${wf}" "${key}")" || "$(dogfood_value "${wf}" "${key}")" == '""' ]]; then
                    echo "${name}: L2 caller lacks ${key}" >&2
                    return 1
                fi
            done
        fi
        count=$((count + 1))
    done
    [ "${count}" -eq 11 ]
}

@test "dogfood callers repeat no reusable default and no removed input" {
    local wf name line
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        [[ -n "$(dogfood_reusable "${wf}")" ]] || continue
        name="$(basename "${wf}")"
        while IFS= read -r line; do
            case "${line}" in
                'agent_checker_skill_name: loop-verifier' | 'agent_edit_denylist: ""' | 'detect_env_json: "{}"' | \
                    'budget_max_cost_usd_per_day: 10' | 'budget_max_runs_per_day: 10' | \
                    'detect_max_targets: 3' | 'detect_pr_bot_allowlist: ""' | 'detect_pr_denylist: draft,label:no-loop' | \
                    'detect_pr_enabled: false' | 'environment: default' | 'pr_body: ""')
                    echo "${name}: repeats a default: ${line}" >&2
                    return 1
                    ;;
                may_edit:* | git_landing_*:* | dispatch_hook_token:* | budget_file:* | budget_max_tokens_per_day:*)
                    echo "${name}: removed input: ${line}" >&2
                    return 1
                    ;;
            esac
        done < <(dogfood_with "${wf}")
    done
}

@test "example loop callers pass only declared inputs and every required input of the reusable they call" {
    local wf reusable key count=0
    local -a declared required passed
    for wf in "${ROOT}"/.github/workflows/example/on-ci-loop-caller*.yaml; do
        reusable="$(awk '/^    uses: y-miyazaki\/config\/\.github\/workflows\/ci-loop-caller/ {sub(/^    uses: y-miyazaki\/config\//, ""); sub(/@.*/, ""); print; exit}' "${wf}")"
        [[ -n ${reusable} ]]
        mapfile -t declared < <(workflow_inputs "${ROOT}/${reusable}")
        mapfile -t required < <(workflow_required_inputs "${ROOT}/${reusable}")
        mapfile -t passed < <(awk '
            /^    uses: y-miyazaki\/config\/\.github\/workflows\/ci-loop-caller/ {f=1; next}
            f && /^    with:/ {inwith=1; next}
            inwith && /^      [a-zA-Z0-9_]+:/ {sub(/^      /, ""); sub(/:.*/, ""); print; next}
            inwith && /^    [a-z]/ {exit}
        ' "${wf}")
        [ "${#passed[@]}" -gt 3 ]
        for key in "${passed[@]}"; do
            if ! printf '%s\n' "${declared[@]}" | grep -qx "${key}"; then
                echo "$(basename "${wf}"): ${reusable} has no input ${key}" >&2
                return 1
            fi
        done
        for key in "${required[@]}"; do
            if ! printf '%s\n' "${passed[@]}" | grep -qx "${key}"; then
                echo "$(basename "${wf}"): required ${reusable} input ${key} not passed" >&2
                return 1
            fi
        done
        count=$((count + 1))
    done
    [ "${count}" -eq 2 ]
}

@test "finalize-l1 has issues write and no pull-requests write" {
    local block
    block="$(job_block "${AGENT}" finalize-l1)"
    grep -qxF '      contents: write' <<< "${block}"
    grep -qxF '      issues: write' <<< "${block}"
    if grep -n 'pull-requests: write' <<< "${block}"; then
        return 1
    fi
}

@test "finalize-l1 persists run-log after agent-l1" {
    grep -A72 '^  finalize-l1:' "${AGENT}" | grep -q 'loop-run-log'
    grep -A20 '^  finalize-l1:' "${AGENT}" | grep -q "inputs.level == 'L1'"
    grep -A15 '^  finalize-l1:' "${AGENT}" | grep -q 'needs: agent-l1'
}

@test "finalize jobs log the loop-finalize outcome and failure stage with defaults only" {
    local job step agent
    for job in finalize-l1 finalize-l2; do
        agent="agent-l1"
        [[ ${job} == finalize-l2 ]] && agent="agent-l2"
        step="$(job_block "${AGENT}" "${job}" | step_block 'Append Run Log')"
        grep -qxF '        if: always()' <<< "${step}"
        # Literal GitHub Actions expressions; do not expand.
        # shellcheck disable=SC2016
        grep -qxF "          agent_result: \${{ needs.${agent}.result }}" <<< "${step}"
        # shellcheck disable=SC2016
        grep -qxF '          failure_message: ${{ steps.finalize.outputs.failure_message }}' <<< "${step}"
        # shellcheck disable=SC2016
        grep -qxF "          failure_stage: \${{ steps.finalize.outputs.failure_stage || (steps.finalize.outputs.outcome == '' && 'finalize' || '') }}" <<< "${step}"
        # shellcheck disable=SC2016
        grep -qxF "          outcome: \${{ steps.finalize.outputs.outcome || 'error' }}" <<< "${step}"
    done
}

@test "finalize jobs keep no run-log decision outside loop-finalize" {
    local job block count
    for job in finalize-l1 finalize-l2; do
        block="$(job_block "${AGENT}" "${job}")"
        if grep -qE 'run_log_meta|Resolve Run Log Metadata' <<< "${block}"; then
            echo "${job} still has a run-log decision step" >&2
            return 1
        fi
        # shellcheck disable=SC2016
        if grep -E '^ +outcome: ' <<< "${block}" | grep -vxF "          outcome: \${{ steps.finalize.outputs.outcome || 'error' }}"; then
            echo "${job} has an outcome expression other than the default" >&2
            return 1
        fi
        count="$(grep -cE '^ +outcome: ' <<< "${block}")"
        # Append Run Log and Notify Target
        [ "${count}" -eq 2 ]
    done
}

@test "both finalize jobs notify the target through loop-notify-pr, a failure message first" {
    local step
    step="$(job_block "${AGENT}" finalize-l1 | step_block 'Notify Target')"
    grep -qF 'loop-notify-pr@' <<< "${step}"
    grep -qF 'continue-on-error: true' <<< "${step}"
    grep -qF "fromJSON(inputs.target_json || '{}').entity.number != ''" <<< "${step}"
    grep -qF 'reject_reason: ${{ steps.finalize.outputs.failure_message' <<< "${step}"

    grep -qF ".to.pr_number // .entity.number // empty" <<< "$(job_block "${AGENT}" finalize-l2 | step_block 'Parse Target')"
    step="$(job_block "${AGENT}" finalize-l2 | step_block 'Notify Target')"
    grep -qF 'loop-notify-pr@' <<< "${step}"
    grep -qF 'pr_number: ${{ steps.target.outputs.notify_number }}' <<< "${step}"
    grep -qF 'reject_reason: ${{ steps.finalize.outputs.failure_message || needs.agent-l2.outputs.reason }}' <<< "${step}"
}

@test "finalize-l2 passes the agent failure stage and message to loop-finalize" {
    local step
    step="$(job_block "${AGENT}" finalize-l2 | step_block 'Finalize')"
    # shellcheck disable=SC2016
    grep -qxF '          agent_failure_message: ${{ needs.agent-l2.outputs.failure_message }}' <<< "${step}"
    # shellcheck disable=SC2016
    grep -qxF '          agent_failure_stage: ${{ needs.agent-l2.outputs.failure_stage }}' <<< "${step}"
    step="$(job_block "${AGENT}" finalize-l1 | step_block 'Finalize')"
    if grep -q 'agent_failure_' <<< "${step}"; then
        return 1
    fi
}

@test "finalize-l1 runs loop-finalize with an empty current_sha and branch" {
    local step
    step="$(job_block "${AGENT}" finalize-l1 | step_block 'Finalize')"
    grep -qF 'uses: y-miyazaki/config/.github/actions/loop-finalize@' <<< "${step}"
    grep -qxF '        continue-on-error: true' <<< "${step}"
    grep -qxF '        id: finalize' <<< "${step}"
    grep -qxF '          current_sha: ""' <<< "${step}"
    grep -qxF '          branch: ""' <<< "${step}"
    # Literal GitHub Actions expressions; do not expand.
    # shellcheck disable=SC2016
    grep -qxF "          message_json: \${{ needs.agent-l1.outputs.message_json || '' }}" <<< "${step}"
    # shellcheck disable=SC2016
    grep -qxF '          finalize_label_allowlist: ${{ inputs.finalize_label_allowlist }}' <<< "${step}"
}

@test "finalize-l1 warns when a successful agent left no message" {
    local step
    step="$(job_block "${AGENT}" finalize-l1 | step_block 'Warn Missing Message')"
    grep -qxF "        if: needs.agent-l1.result == 'success' && needs.agent-l1.outputs.message_json == '' && inputs.delivery == 'issue_comment'" <<< "${step}"
    grep -qF '::warning' <<< "${step}"
}

@test "finalize-l2 downloads the bundle and passes the push inputs" {
    local block step expected line
    block="$(job_block "${AGENT}" finalize-l2)"
    # Drop the blank and comment lines that step_block carries over from the next step.
    step="$(step_block 'Download Agent Bundle' <<< "${block}" | grep -vE '^ *(#|$)')"
    [[ -n ${step} ]]
    # Literal GitHub Actions expressions; do not expand.
    # shellcheck disable=SC2016
    expected="$(printf '%s\n' \
        '      - name: Download Agent Bundle' \
        '        continue-on-error: true' \
        "        if: needs.agent-l2.result == 'success' && needs.agent-l2.outputs.has_changes == 'true'" \
        '        uses: actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333 # v8.0.2' \
        '        with:' \
        '          name: ${{ needs.agent-l2.outputs.bundle_artifact_name }}' \
        '          path: ${{ runner.temp }}/loop-agent-bundle')"
    [ "${step}" = "${expected}" ]
    # The bundle is fetched after the token is resolved and before Finalize runs.
    awk '/^      - name: Resolve GitHub Token$/ {r=NR} /^      - name: Download Agent Bundle$/ {d=NR} /^      - name: Finalize$/ {f=NR} END {exit !(r && d && f && r < d && d < f)}' <<< "${block}"
    step="$(step_block 'Finalize' <<< "${block}")"
    # shellcheck disable=SC2016
    for line in \
        '          agent_branch_prefix: ${{ inputs.agent_branch_prefix }}' \
        '          agent_bundle_dir: ${{ runner.temp }}/loop-agent-bundle' \
        '          agent_edit_allowlist: ${{ inputs.agent_edit_allowlist }}' \
        '          agent_edit_denylist: ${{ inputs.agent_edit_denylist }}' \
        '          agent_maker_skill_name: ${{ inputs.agent_maker_skill_name }}'; do
        grep -qxF "${line}" <<< "${step}"
    done
    if grep -n 'execute_branch' "${AGENT}"; then
        return 1
    fi
    step="$(job_block "${AGENT}" finalize-l1 | step_block 'Finalize')"
    if grep -nE 'agent_(branch_prefix|bundle_dir|edit_allowlist|edit_denylist|maker_skill_name):' <<< "${step}"; then
        return 1
    fi
}

@test "finalize-l2 has issues write" {
    local block step
    block="$(job_block "${AGENT}" finalize-l2)"
    grep -qxF '      issues: write' <<< "${block}"
    step="$(step_block 'Finalize' <<< "${block}")"
    # Literal GitHub Actions expression; do not expand.
    # shellcheck disable=SC2016
    grep -qxF '          finalize_label_allowlist: ${{ inputs.finalize_label_allowlist }}' <<< "${step}"
}

@test "finalize-l2 job if does not require finalize_enabled" {
    local block
    block="$(job_if_block "${AGENT}" 'finalize-l2')"
    [[ ${block} == *"inputs.level == 'L2'"* ]]
    if [[ ${block} == *finalize_enabled* ]]; then
        return 1
    fi
}

@test "finalize-l2 parse target reads key, current sha and the number to notify from target_json" {
    local script out
    script="$(job_block "${AGENT}" finalize-l2 | step_block 'Parse Target' | run_script)"
    [[ -n ${script} ]]
    out="${BATS_TEST_TMPDIR}/github_output"
    : > "${out}"
    run env GITHUB_OUTPUT="${out}" GITHUB_RUN_ATTEMPT=1 \
        TARGET_JSON='{"key":"pull_request:7","mode":"pull_request","base":{"branch":"main"},"from":{"branch":"feat","ref":"def456"},"to":{"branch":"feat","pr_number":7}}' \
        bash -c "${script}"
    [ "$status" -eq 0 ]
    [ "$(cat "${out}")" = "$(printf '%s\n' from_ref=def456 key=pull_request:7 notify_number=7)" ]
    # An entity target has no to.pr_number: the Issue or PR that started the run is notified.
    : > "${out}"
    GITHUB_OUTPUT="${out}" GITHUB_RUN_ATTEMPT=1 TARGET_JSON='{"key":"issue:8","entity":{"kind":"issue","number":8},"from":{"ref":"abc"},"to":{"branch":"main"}}' run bash -c "${script}"
    [ "$status" -eq 0 ]
    [ "$(cat "${out}")" = "$(printf '%s\n' from_ref=abc key=issue:8 notify_number=8)" ]
    : > "${out}"
    run env GITHUB_OUTPUT="${out}" GITHUB_RUN_ATTEMPT=1 TARGET_JSON='' bash -c "${script}"
    [ "$status" -eq 0 ]
    [ "$(cat "${out}")" = "$(printf '%s\n' from_ref= key= notify_number=)" ]
}

@test "finalize-l2 runs loop-finalize with no step if" {
    local -a steps
    mapfile -d '' -t steps < <(job_block "${AGENT}" finalize-l2 > "${BATS_TEST_TMPDIR}/job" && steps_using "${BATS_TEST_TMPDIR}/job" loop-finalize)
    [ "${#steps[@]}" -eq 1 ]
    grep -qxF '        id: finalize' <<< "${steps[0]}"
    if grep -q '^        if:' <<< "${steps[0]}"; then
        return 1
    fi
}

@test "github-pr-revise caller watches a scoped PR head" {
    local wf="${ROOT}/.github/workflows/on-loop-github-pr-revise.yaml"
    [ "$(dogfood_value "${wf}" detect_pr_enabled)" = true ]
    # detect_pr_number is a number input: the expression must go through fromJSON, or a
    # workflow_dispatch run fails at startup with no jobs ("workflow file issue").
    # shellcheck disable=SC2016 # literal GitHub Actions expression; must stay single-quoted
    [[ "$(dogfood_value "${wf}" detect_pr_number)" == '${{ fromJSON('*'inputs.pr_number || 0) }}' ]]
    [ "$(dogfood_value "${wf}" detect_pr_denylist)" = 'label:no-loop' ]
    # pr_push rejects detect_branch_match (spec 7-3).
    if dogfood_with "${wf}" | grep -q '^detect_branch_match:'; then
        return 1
    fi
}

@test "github-pr-revise manual dispatch offers delivery pr_push or pr_create" {
    local wf="${ROOT}/.github/workflows/on-loop-github-pr-revise.yaml" block
    block="$(awk '
        /^      delivery:/ {f=1; print; next}
        f && /^      [a-z_]+:/ {exit}
        f
    ' "${wf}")"
    grep -qxF '        type: choice' <<< "${block}"
    grep -qxF '        default: pr_push' <<< "${block}"
    [ "$(grep -c '^          - ' <<< "${block}")" -eq 2 ]
    grep -qxF '          - pr_create' <<< "${block}"
    grep -qxF '          - pr_push' <<< "${block}"
    if grep -q 'git_landing' "${wf}"; then
        return 1
    fi
}

@test "loop action env blocks are alphabetically ordered" {
    local checker
    checker="${ROOT}/scripts/lib/yaml_map_order.py"
    python3 "${checker}" check \
        "${ROOT}/.github/actions/loop-detect/action.yml" \
        "${ROOT}/.github/actions/loop-execute/action.yml"
}

@test "loop action steps pass only declared inputs and every required input" {
    local wf action keys key checked=""
    local -a declared required
    for wf in "${BRANCH_CALLER}" "${AGENT}"; do
        while IFS=$'\t' read -r action keys; do
            [[ -f "${ACTIONS_DIR}/${action}/action.yml" ]]
            mapfile -t declared < <(action_inputs "${action}")
            mapfile -t required < <(action_required_inputs "${action}")
            [ "${#declared[@]}" -gt 0 ]
            for key in ${keys}; do
                if ! printf '%s\n' "${declared[@]}" | grep -qx "${key}"; then
                    echo "$(basename "${wf}"): ${action} has no input ${key}" >&2
                    return 1
                fi
            done
            for key in "${required[@]}"; do
                if [[ " ${keys} " != *" ${key} "* ]]; then
                    echo "$(basename "${wf}"): required ${action} input ${key} not passed" >&2
                    return 1
                fi
            done
            checked="${checked} ${action}"
        done < <(pinned_action_steps "${wf}")
    done
    for action in loop-agent-once loop-detect loop-execute loop-finalize \
        loop-notify-pr loop-resolve-push-token loop-run-log loop-worktree-setup; do
        [[ " ${checked} " == *" ${action} "* ]]
    done
}

@test "loop workflows do not use deprecated prompt_instructions input" {
    local f
    for f in "${ROOT}"/.github/workflows/on-loop-*.yaml \
        "${ROOT}"/.github/workflows/example/on-ci-loop-caller*.yaml \
        "${BRANCH_CALLER}" \
        "${ROOT}"/.github/actions/loop-detect/action.yml; do
        if grep -qE '^[[:space:]]+prompt_instructions:' "${f}"; then
            echo "deprecated prompt_instructions in ${f}" >&2
            return 1
        fi
    done
}

@test "loop workflows do not use deprecated skill_name or verifier_skill_name inputs" {
    local f
    for f in "${ROOT}"/.github/workflows/on-loop-*.yaml \
        "${ROOT}"/.github/workflows/example/on-ci-loop-caller*.yaml \
        "${BRANCH_CALLER}" \
        "${ROOT}"/.github/actions/loop-detect/action.yml \
        "${ROOT}"/.github/actions/loop-execute/action.yml \
        "${AGENT}"; do
        if grep -qE '^[[:space:]]+(skill_name|verifier_skill_name):' "${f}"; then
            echo "deprecated skill input in ${f}" >&2
            return 1
        fi
    done
}

@test "loop-run-log steps receive state_branch from inputs with no fallback expression" {
    local wf step count=0
    local -a steps
    for wf in "${BRANCH_CALLER}" "${AGENT}"; do
        mapfile -d '' -t steps < <(steps_using "${wf}" loop-run-log)
        for step in "${steps[@]}"; do
            # Literal GitHub Actions expression; do not expand.
            # shellcheck disable=SC2016
            grep -qxF '          state_branch: ${{ inputs.state_branch }}' <<< "${step}"
            if grep -q 'base_branch' <<< "${step}"; then
                return 1
            fi
            count=$((count + 1))
        done
    done
    [ "${count}" -eq 3 ]
}

@test "on-loop callers have committed .loop/state-<loop_name>.json" {
    local wf name path
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        name="$(awk '/^      loop_name:/{print $2; exit}' "${wf}")"
        [[ -n ${name} ]] || continue
        path="${ROOT}/.loop/state-${name}.json"
        if [[ ! -f ${path} ]]; then
            echo "missing ${path} for ${wf}" >&2
            return 1
        fi
    done
}

@test "on-loop-state-promote passes declared loop-state-promote inputs and state_branch main" {
    local wf="${ROOT}/.github/workflows/on-loop-state-promote.yaml" key
    local -a declared required passed
    mapfile -t declared < <(action_inputs loop-state-promote)
    mapfile -t required < <(action_required_inputs loop-state-promote)
    mapfile -t passed < <(awk '
        /uses: y-miyazaki\/config\/\.github\/actions\/loop-state-promote(@.*)?$/ {f=1; next}
        f && /^        with:/ {inwith=1; next}
        inwith && /^          [a-zA-Z0-9_]+:/ {k=$1; sub(/:$/, "", k); print k; next}
        inwith {exit}
    ' "${wf}")
    [ "${#passed[@]}" -ge 4 ]
    for key in "${passed[@]}"; do
        printf '%s\n' "${declared[@]}" | grep -qx "${key}"
    done
    for key in "${required[@]}"; do
        printf '%s\n' "${passed[@]}" | grep -qx "${key}"
    done
    grep -qxF '          state_branch: main' "${wf}"
}

@test "reusable workflows use no pre-rename input or env names" {
    # base_branch, handoff_key and current_sha stay valid as with: keys of
    # loop-execute / loop-finalize; the ci-loop-agent input check covers them.
    local wf name
    local -a old_names=(
        trigger_thread_ack_comment additional_commit_paths agent_allowed_tools allowlist
        auto_merge base_ref branch_match branch_match_mode branch_prefix branch_state
        cli_version commit_message denylist detect_domain_env_json dispatch_hook_script
        dispatch_hook_token domain_persistence_script effort engine finalize_enabled
        git_landing_integration git_landing_pull_request infer_files_pattern labels
        loop_branch_match loop_integration_branches loop_max_targets_per_schedule
        loop_pr_enabled loop_pr_exclude loop_pr_include_bots loop_priority
        loop_scoped_pr_number max_attempts max_targets_per_schedule max_turns may_edit
        model no_changes_verdict outcome_override pr_enabled pr_exclude pr_include_bots
        priority scoped_pr_number state_push_branch write_target
        DETECT_DOMAIN_ENV_JSON ENGINE finalize_hook_script FINALIZE_HOOK_SCRIPT detect_hook_script DETECT_HOOK_SCRIPT
    )
    for wf in "${BRANCH_CALLER}" "${AGENT}"; do
        for name in "${old_names[@]}"; do
            if grep -qE "^[[:space:]]+${name}:" "${wf}"; then
                echo "$(basename "${wf}"): old name ${name}" >&2
                return 1
            fi
            if grep -qF "inputs.${name} " "${wf}" || grep -qF "outputs.${name} " "${wf}"; then
                echo "$(basename "${wf}"): old reference ${name}" >&2
                return 1
            fi
        done
    done
}

@test "target_json is described as required at every level" {
    input_block "${AGENT}" target_json | grep -qF 'required at every level'
}

@test "no tracked file outside docs/superpowers names finalize_hook_script" {
    run git -C "${ROOT}" grep -l -e finalize_hook_script -e FINALIZE_HOOK_SCRIPT -- . ':!docs/superpowers' ':!.agents' ':!.claude/skills' ':!apm_modules' ':!apm.lock.yaml' ':!test/bats/github-actions/loop-caller-parity.bats' ':!scripts/self/ci/loop_input_topology.py'
    [ "${status}" -eq 1 ]
    [ -z "${output}" ]
}

@test "no loop-finalize step or lib/loop script edits a posted comment or review" {
    local -a files=(
        "${ROOT}/.github/actions/loop-finalize/action.yml"
        "${ROOT}"/.github/actions/loop-finalize/lib/*.sh
        "${ROOT}"/.github/actions/loop-finalize/lib/internal/*.sh
        "${ROOT}"/.github/actions/loop-notify-pr/lib/*.sh
        "${ROOT}"/.github/actions/loop-notify-pr/lib/internal/*.sh
        "${ROOT}"/.github/actions/lib/loop/*.sh
    )
    run grep -nE -e '-X PATCH' -e '--method PATCH' -e 'edit-last' -e 'pulls/[^ ]*/reviews/[0-9]' "${files[@]}"
    # 1 = no match; 2 = a missing file or a read error, which must fail rather than pass vacuously.
    [ "${status}" -le 1 ]
    # Agent permission rules ('Bash(gh api *-X PATCH*)' in agent.sh) deny these calls; they are not edits.
    [ -z "$(grep -vE ":[[:space:]]*'Bash\(" <<< "${output}" || true)" ]
}

# triage_block FILE KEY: print the block scalar lines of KEY in the caller FILE (blank lines kept only inside the block)
triage_block() {
    awk -v key="      $2: |" '
        $0 == key {f=1; next}
        f && /^$/ {blank++; next}
        f && /^        / {for (; blank > 0; blank--) print ""; sub(/^        /, ""); print; next}
        f {exit}
    ' "$1"
}

@test "triage caller delivers issue_comment with the label allowlist" {
    local wf="${ROOT}/.github/workflows/on-loop-github-issue-triage.yaml"
    [ "$(dogfood_value "${wf}" delivery)" = "issue_comment" ]
    run triage_block "${wf}" finalize_label_allowlist
    [ "${status}" -eq 0 ]
    [ "${output}" = "$(printf '%s\n' needs-triage bug feature question documentation triage:needs-info triage:ready triage:failed)" ]
    run ! grep -q autofix <<< "${output}"
}

@test "triage caller grants no write gh commands to the agent" {
    local wf="${ROOT}/.github/workflows/on-loop-github-issue-triage.yaml" block
    block="$(triage_block "${wf}" agent_tool_allowlist)"
    [ -n "${block}" ]
    for pat in 'gh issue edit' 'gh label create' 'gh issue comment' 'Bash(gh api:*)'; do
        if grep -qF "${pat}" <<< "${block}"; then
            echo "agent_tool_allowlist grants ${pat}" >&2
            return 1
        fi
    done
    grep -qxF 'Bash(gh api -X GET:*)' <<< "${block}"
    grep -qxF 'Bash(gh issue view:*)' <<< "${block}"
    grep -qxF 'Bash(gh label list:*)' <<< "${block}"
    grep -qxF 'Bash(gh repo view:*)' <<< "${block}"
}

@test "L2 callers grant no write gh commands to the agent" {
    local name wf block pat
    for name in github-pr-revise github-issue-autofix ci-sweeper github-pr-review; do
        wf="${ROOT}/.github/workflows/on-loop-${name}.yaml"
        block="$(triage_block "${wf}" agent_tool_allowlist)"
        [ -n "${block}" ]
        for pat in 'Bash(gh api:*)' 'gh pr comment' 'gh issue comment' 'gh issue edit' 'gh label create'; do
            if grep -qF "${pat}" <<< "${block}"; then
                echo "${name}: agent_tool_allowlist grants ${pat}" >&2
                return 1
            fi
        done
    done
}

# expected_tool_allowlist NAME: print the agent_tool_allowlist lines the NAME caller must declare
expected_tool_allowlist() {
    case "$1" in
        changelog)
            cat << 'EOF'
Bash(jq:*)
EOF
            ;;
        code-review)
            cat << 'EOF'
Bash(git cat-file:*)
Bash(git ls-files:*)
Bash(git rev-parse:*)
EOF
            ;;
        docs-updater | tech-debt | test-gap)
            cat << 'EOF'
Bash(git remote get-url:*)
EOF
            ;;
        refactor)
            cat << 'EOF'
Bash(git remote get-url:*)
Bash(bash .claude/skills/github-actions-validation/scripts/validate.sh:*)
Bash(bash .claude/skills/go-validation/scripts/validate.sh:*)
Bash(bash .claude/skills/markdown-validation/scripts/validate.sh:*)
Bash(bash .claude/skills/python-validation/scripts/validate.sh:*)
Bash(bash .claude/skills/shell-script-validation/scripts/validate.sh:*)
EOF
            ;;
        ci-sweeper)
            cat << 'EOF'
Bash(gh api -X GET:*)
Bash(gh run list:*)
Bash(gh run view:*)
Bash(git remote get-url:*)
EOF
            ;;
        github-issue-autofix)
            cat << 'EOF'
Bash(gh api -X GET:*)
Bash(gh issue view:*)
Bash(gh pr list:*)
Bash(gh pr view:*)
EOF
            ;;
        github-pr-revise)
            cat << 'EOF'
Bash(gh api -X GET:*)
Bash(gh pr view:*)
Bash(gh pr diff:*)
EOF
            ;;
        github-pr-review)
            cat << 'EOF'
Bash(gh api -X GET:*)
Bash(gh issue view:*)
Bash(gh pr diff:*)
Bash(gh pr view:*)
Bash(git show:*)
EOF
            ;;
        github-issue-triage)
            cat << 'EOF'
Bash(gh api -X GET:*)
Bash(gh issue view:*)
Bash(gh label list:*)
Bash(gh repo view:*)
EOF
            ;;
        *) return 1 ;;
    esac
}

LOOP_AGENT_CALLERS=(changelog code-review docs-updater refactor tech-debt test-gap ci-sweeper github-issue-autofix github-pr-revise github-pr-review github-issue-triage)

@test "callers declare the tool rules their skill needs without host allow rules" {
    local name wf actual expected
    for name in "${LOOP_AGENT_CALLERS[@]}"; do
        wf="${ROOT}/.github/workflows/on-loop-${name}.yaml"
        [ -f "${wf}" ]
        actual="$(triage_block "${wf}" agent_tool_allowlist)"
        expected="$(expected_tool_allowlist "${name}")"
        if [ "${actual}" != "${expected}" ]; then
            printf '%s: agent_tool_allowlist mismatch\n--- expected\n%s\n--- actual\n%s\n' "${name}" "${expected}" "${actual}" >&2
            return 1
        fi
    done
}

@test "callers that read untrusted text allow no repository script and say so in maker instructions" {
    local name wf
    for name in ci-sweeper github-issue-autofix github-pr-revise; do
        wf="${ROOT}/.github/workflows/on-loop-${name}.yaml"
        run ! grep -qF 'Bash(bash .claude/skills/' "${wf}"
        grep -qF 'Do not run validation scripts or tests' "${wf}"
    done
}

@test "callers that run validation scripts pin the script form in maker instructions" {
    local name=refactor wf block rules line
    local sentence="Run a validation skill's script from the repository root by this exact form: \`bash .claude/skills/<skill>/scripts/validate.sh [path]\` (other forms such as cd into the skill directory or an absolute path are denied in CI)."
    wf="${ROOT}/.github/workflows/on-loop-${name}.yaml"
    block="$(triage_block "${wf}" agent_maker_instructions)"
    if ! grep -qF "${sentence}" <<< "${block}"; then
        echo "${name}: maker instructions lack the validation script form sentence" >&2
        return 1
    fi
    rules="$(triage_block "${wf}" agent_tool_allowlist | grep -F 'validate.sh')"
    [ -n "${rules}" ]
    while IFS= read -r line; do
        if [[ ${line} != 'Bash(bash .claude/skills/'* ]]; then
            echo "${name}: validation rule not in pinned form: ${line}" >&2
            return 1
        fi
    done <<< "${rules}"
}

@test "no caller allowlist repeats the platform read baseline or a platform deny rule" {
    local name wf block pat
    for name in "${LOOP_AGENT_CALLERS[@]}"; do
        wf="${ROOT}/.github/workflows/on-loop-${name}.yaml"
        block="$(triage_block "${wf}" agent_tool_allowlist)"
        for pat in 'Bash(git diff:*)' 'Bash(git log:*)' 'Bash(git status:*)' 'Bash(gh pr comment' 'Bash(gh issue comment' 'Bash(gh issue edit' 'Bash(gh label create' 'Bash(git push' 'Bash(curl' 'Bash(bash:*)' 'Bash(bash -c'; do
            if grep -qF "${pat}" <<< "${block}"; then
                echo "${name}: agent_tool_allowlist contains ${pat}" >&2
                return 1
            fi
        done
        if [ "${name}" != github-pr-review ] && grep -qF 'Bash(git show:*)' <<< "${block}"; then
            echo "${name}: agent_tool_allowlist repeats Bash(git show:*)" >&2
            return 1
        fi
    done
}

@test "triage caller comment no longer says host project settings apply" {
    local wf="${ROOT}/.github/workflows/on-loop-github-issue-triage.yaml" comment
    run ! grep -qF 'still apply via --setting-sources project' "${wf}"
    comment="$(awk '/^      agent_maker_skill_name:/ {f=1; next} f && /^      #/ {print; next} f {exit}' "${wf}")"
    [ -n "${comment}" ]
    grep -qw 'no' <<< "${comment}"
    grep -qF 'workspace trust' <<< "${comment}"
}

@test "triage caller intake admits needs-triage and triage:needs-info labels only" {
    local wf="${ROOT}/.github/workflows/on-loop-github-issue-triage.yaml" gate
    gate="$(awk '/^    if: >-$/ {f=1; next} f && /^    uses:/ {exit} f {print}' "${wf}")"
    [ -n "${gate}" ]
    grep -qF "fromJSON('[\"needs-triage\",\"triage:needs-info\"]')" <<< "${gate}"
    [[ ${gate} != *'triage:ready'* ]]
}

@test "triage maker instructions point at the message directory" {
    local wf="${ROOT}/.github/workflows/on-loop-github-issue-triage.yaml" block
    block="$(triage_block "${wf}" agent_maker_instructions)"
    grep -qF 'message.md' <<< "${block}"
    grep -qF 'message_labels.json' <<< "${block}"
    [[ ${block} != *'platform hook'* ]]
    run ! grep -qF 'Your final message IS the comment' <<< "${block}"
}

@test "reusable agent_tool_allowlist descriptions state host allow rules are not applied" {
    local wf desc
    for wf in "${BRANCH_CALLER}" "${AGENT}"; do
        desc="$(awk '/^      agent_tool_allowlist:$/ {f=1; next} f && /^        description:/ {print; exit}' "${wf}")"
        [ -n "${desc}" ]
        [[ ${desc} != *'grants nothing beyond the repository'* ]]
        [[ ${desc} == *'allow rules are not applied in CI'* ]]
        [[ ${desc} == *'Bash(gh issue view:*)'* ]]
    done
}

@test "agent_tool_denylist is wired to detect and agent-l2 only" {
    local keys
    keys="$(pinned_action_steps "${BRANCH_CALLER}")"
    grep -P '^loop-detect\t' <<< "${keys}" | grep -q ' agent_tool_denylist'
    grep -P '^loop-detect\t' <<< "${keys}" | grep -q ' agent_engine'
    agent_call_with_keys "${BRANCH_CALLER}" | grep -qx agent_tool_denylist
    job_block "${AGENT}" agent-l2 | grep -q 'agent_tool_denylist: ${{ inputs.agent_tool_denylist }}'
    run ! grep -q agent_tool_denylist <(job_block "${AGENT}" agent-l1)
    workflow_inputs "${BRANCH_CALLER}" | grep -qx agent_tool_denylist
    workflow_inputs "${AGENT}" | grep -qx agent_tool_denylist
}

@test "detect_items defaults to false in ci-loop-caller and loop-detect and reaches the detect env" {
    local keys
    input_block "${BRANCH_CALLER}" detect_items | grep -qx '        default: false'
    input_block "${BRANCH_CALLER}" detect_items | grep -qx '        type: boolean'
    [ -z "$(workflow_required_inputs "${BRANCH_CALLER}" | grep -x detect_items)" ]
    action_inputs loop-detect | grep -qx detect_items
    [ -z "$(action_required_inputs loop-detect | grep -x detect_items)" ]
    awk '/^  detect_items:/ {f = 1; next} f && /^  [a-z]/ {exit} f' "${ACTIONS_DIR}/loop-detect/action.yml" \
        | grep -qx '    default: "false"'
    keys="$(pinned_action_steps "${BRANCH_CALLER}")"
    grep -P '^loop-detect\t' <<< "${keys}" | grep -q ' detect_items'
    grep -qF "detect_items: \${{ inputs.detect_items && 'true' || 'false' }}" "${BRANCH_CALLER}"
    grep -qF 'DETECT_ITEMS: ${{ inputs.detect_items }}' "${ACTIONS_DIR}/loop-detect/action.yml"
}

@test "detect_script is optional in ci-loop-caller and loop-detect, and the entity path rejects an empty one" {
    [ -z "$(workflow_required_inputs "${BRANCH_CALLER}" | grep -x detect_script)" ]
    [ -z "$(action_required_inputs loop-detect | grep -x detect_script)" ]
    grep -qF 'DETECT_SCRIPT is empty' "${ACTIONS_DIR}/loop-detect/lib/entity.sh"
    input_block "${BRANCH_CALLER}" detect_script | grep -qF 'default: ""'
    input_block "${BRANCH_CALLER}" detect_script | grep -qi 'built-in'
}

@test "finalize_issue_limit defaults to 5 and reaches loop-detect and both finalize steps" {
    local keys
    input_block "${BRANCH_CALLER}" finalize_issue_limit | grep -q 'default: 5'
    input_block "${AGENT}" finalize_issue_limit | grep -q 'default: 5'
    keys="$(pinned_action_steps "${BRANCH_CALLER}")"
    grep -P '^loop-detect\t' <<< "${keys}" | grep -q ' finalize_issue_limit'
    agent_call_with_keys "${BRANCH_CALLER}" | grep -qx finalize_issue_limit
    [ "$(grep -c 'finalize_issue_limit: ${{ format' "${AGENT}")" -eq 2 ]
    action_inputs loop-finalize | grep -qx finalize_issue_limit
    action_inputs loop-detect | grep -qx finalize_issue_limit
}

@test "issue_create callers never apply an intake label" {
    local wf block checked=0 label
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        [[ "$(dogfood_value "${wf}" delivery)" == "issue_create" ]] || continue
        block="$(triage_block "${wf}" finalize_label_allowlist)"
        [ -n "${block}" ]
        for label in autofix needs-triage triage:needs-info; do
            run ! grep -qx "${label}" <<< "${block}"
        done
        checked=$((checked + 1))
    done
    [ "${checked}" -ge 1 ]
}

@test "on-loop-code-review uses L2 issue_create with REJECT on unchanged and denies Agent" {
    local wf="${ROOT}/.github/workflows/on-loop-code-review.yaml"
    [ -f "${wf}" ]
    [ "$(dogfood_value "${wf}" level)" = "L2" ]
    [ "$(dogfood_value "${wf}" delivery)" = "issue_create" ]
    [ "$(dogfood_value "${wf}" agent_unchanged_verdict)" = "REJECT" ]
    [ "$(dogfood_value "${wf}" agent_engine)" = "claude" ]
    [ "$(dogfood_value "${wf}" loop_name)" = "code-review" ]
    [ "$(dogfood_value "${wf}" finalize_issue_limit)" = "3" ]
    [ "$(dogfood_value "${wf}" agent_edit_target)" = "report" ]
    [ "$(dogfood_value "${wf}" agent_edit_allowlist)" = ".loop-code-review/findings.json" ]
    [ "$(dogfood_value "${wf}" finalize_script)" = "scripts/self/loop/render_code_review_issues.sh" ]
    [ -z "$(dogfood_value "${wf}" detect_script)" ]
    [ "$(triage_block "${wf}" agent_tool_denylist)" = "Agent" ]
    [ "$(triage_block "${wf}" finalize_label_allowlist)" = "loop:code-review" ]
    run dogfood_value "${wf}" agent_cli_version
    [[ $output =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
    grep -qx '  group: loop-state-main' "${wf}"
    grep -q 'cron:' "${wf}"
}

@test "every claude loop caller pins the exact CLI version of mise.toml" {
    local file callers pins versions mise_version
    for file in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        callers=$(grep -cE '^      agent_engine: claude$' "${file}" || true)
        pins=$(grep -cE '^      agent_cli_version: [0-9]+\.[0-9]+\.[0-9]+$' "${file}" || true)
        echo "${file}: ${callers} claude jobs, ${pins} pins"
        [ "${callers}" -eq "${pins}" ]
    done
    versions=$(grep -hE '^      agent_cli_version: ' "${ROOT}"/.github/workflows/on-loop-*.yaml | awk '{print $2}' | sort -u)
    mise_version=$(sed -nE 's/^claude = \{ version = "([0-9.]+)".*/\1/p' "${ROOT}/mise.toml")
    [ -n "${mise_version}" ]
    [ "${versions}" = "${mise_version}" ]
}

@test "renovate tracks the claude CLI pin of every loop caller in one group with mise, without automerge" {
    run jq -e '
        (.customManagers // [] | map(select(.depNameTemplate == "@anthropic-ai/claude-code" and .datasourceTemplate == "npm"
            and .managerFilePatterns == ["/^\\.github/workflows/on-loop-[^/]+\\.yaml$/"])) | length) == 1
        and ((.packageRules | map(select((.matchPackageNames // []) | index("@anthropic-ai/claude-code"))) | last
            | .automerge == false and .groupName == "claude-code" and (.matchPackageNames | index("anthropics/claude-code") != null)))' "${ROOT}/.github/renovate.json"
    [ "$status" -eq 0 ]
}

@test "every on-loop caller of ci-loop-caller grants at least the permissions the reusable jobs declare" {
    run python3 -I - "${ROOT}" << 'PY'
import re, sys
from pathlib import Path

root = Path(sys.argv[1])
RANK = {"none": 0, "read": 1, "write": 2}


def perms(block: str) -> dict:
    return {k: v for k, v in re.findall(r"^\s+([a-z-]+): (read|write|none)\b", block, re.M)}


def need(text: str) -> dict:
    # Union of the job-level permissions of every job in the reusable.
    out: dict = {}
    for block in re.findall(r"(?m)^    permissions:\n((?:      .*\n)+)", text):
        for k, v in perms(block).items():
            out[k] = max(out.get(k, "none"), v, key=RANK.get)
    return out


def grant(text: str) -> dict:
    # Permissions of the job that calls ci-loop-caller, else the workflow level.
    m = re.search(r"(?m)^  [a-z0-9-]+:\n(?:    .*\n)*?    permissions:\n((?:      .*\n)+)(?:    .*\n)*?    uses: [^\n]*ci-loop-caller\.yaml", text)
    if m:
        return perms(m.group(1))
    m = re.search(r"(?m)^permissions:\n((?:  .*\n)+)", text)
    return perms(m.group(1)) if m else {}


needed = need((root / ".github/workflows/ci-loop-caller.yaml").read_text())
assert needed.get("contents") == "write", needed
bad = []
checked = 0
for wf in sorted((root / ".github/workflows").glob("on-loop-*.yaml")):
    text = wf.read_text()
    if "ci-loop-caller.yaml" not in text:
        continue
    checked += 1
    have = grant(text)
    for k, v in needed.items():
        if RANK[have.get(k, "none")] < RANK[v]:
            bad.append(f"{wf.name}: {k} needs {v}, grants {have.get(k, 'none')}")
print("\n".join(bad))
sys.exit(1 if bad or checked < 10 else 0)
PY
    [ "$status" -eq 0 ] || {
        echo "${output}" >&2
        return 1
    }
}

@test "target_scope defaults to branch, reaches loop-detect, and on-loop callers that set it set entity" {
    local keys wf value
    input_block "${BRANCH_CALLER}" target_scope | grep -qx '        default: branch'
    keys="$(pinned_action_steps "${BRANCH_CALLER}")"
    grep -P '^loop-detect\t' <<< "${keys}" | grep -q ' target_scope'
    grep -qF 'target_scope: ${{ inputs.target_scope }}' "${BRANCH_CALLER}"
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        value="$(awk '/^      target_scope:/ {print $2; exit}' "${wf}")"
        [[ -z ${value} || ${value} == "entity" ]]
    done
}

@test "every on-loop caller that allows a skill validate.sh denies Edit on .claude/skills in each job" {
    local wf
    for wf in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        grep -q 'Bash(bash .claude/skills/' "${wf}" || continue
        [ "$(grep -c 'Edit(.claude/skills/\*\*)' "${wf}")" -eq "$(grep -c 'agent_tool_allowlist: |' "${wf}")" ]
    done
}

@test "every on-loop fix caller with a ** allowlist denies .github actions, workflows and mise configs" {
    local file jobs denied
    for file in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        # report-target callers never push edits
        [[ $(grep -c 'agent_edit_target: fix' "${file}") -gt 0 ]] || continue
        jobs=$(grep -cF 'agent_edit_allowlist: "**"' "${file}" || true)
        denied=$(grep -cF 'agent_edit_denylist: ".apm/packages/*-hooks-*/**,.github/actions/**,.github/workflows/**,**/.mise*.toml,**/mise*.toml,**/mise*.lock,**/.tool-versions,**/.mise/**,**/.config/mise/**,**/mise/config*.toml,**/.mise-tasks/**,**/mise-tasks/**"' "${file}" || true)
        [ "${jobs}" -eq "${denied}" ]
    done
}

@test "the mise entries of the ** allowlist callers match every mise config location and no ordinary file" {
    # shellcheck source=/dev/null
    source "${ROOT}/.github/actions/lib/loop/_all.sh"
    local path
    AGENT_EDIT_DENYLIST="$(sed -nE 's/^ +agent_edit_denylist: "(.*)"$/\1/p' "${ROOT}/.github/workflows/on-loop-github-pr-revise.yaml")"
    [ -n "${AGENT_EDIT_DENYLIST}" ]
    for path in mise.toml .mise.toml mise.local.toml app/mise.toml mise.lock .tool-versions .mise/config.toml .mise/tasks/a.sh \
        mise/config.toml mise/config.local.toml .config/mise.toml .config/mise/config.toml .config/mise/conf.d/a.toml mise-tasks/a.sh .mise-tasks/a.sh; do
        [ "$(edit_paths_collect_denylist_violations "${path}" | sort -u)" = "${path}" ] || {
            echo "not blocked: ${path}"
            false
        }
    done
    for path in docs/mise.md scripts/mise/run.sh src/main.go; do
        [ -z "$(edit_paths_collect_denylist_violations "${path}")" ] || {
            echo "blocked: ${path}"
            false
        }
    done
}

@test "every on-loop fix job whose allowlist reaches a hook package denies it (boundary violation)" {
    # The hooks run on every agent session, so an agent edit there would run code in the next one.
    # shellcheck source=/dev/null
    source "${ROOT}/.github/actions/lib/loop/_all.sh"
    local file line allow="" deny="" hooks total checked=0
    hooks=$(cd "${ROOT}" && git ls-files '.apm/packages/*-hooks-*')
    [ -n "${hooks}" ]
    total=$(wc -l <<< "${hooks}")
    run edit_paths_path_matches_glob ".apm/packages/github/apm.yml" ".apm/packages/*-hooks-*/**"
    [ "${status}" -ne 0 ]
    for file in "${ROOT}"/.github/workflows/on-loop-*.yaml; do
        while IFS= read -r line; do
            case "${line}" in
                *agent_edit_allowlist:*) allow="${line#*: }" deny="" ;;
                *agent_edit_denylist:*) deny="${line#*: }" ;;
                *"agent_edit_target: fix"*)
                    allow="${allow//\"/}" deny="${deny//\"/}"
                    [ "$(AGENT_EDIT_ALLOWLIST="${allow}" edit_paths_collect_allowlist_violations "${hooks}" | wc -l)" -lt "${total}" ] || continue
                    echo "${file}: hook packages are editable (deny: ${deny})"
                    [ "$(AGENT_EDIT_DENYLIST="${deny}" edit_paths_collect_denylist_violations "${hooks}" | wc -l)" -eq "${total}" ]
                    checked=$((checked + 1))
                    ;;
            esac
        done < "${file}"
    done
    [ "${checked}" -gt 0 ]
}
