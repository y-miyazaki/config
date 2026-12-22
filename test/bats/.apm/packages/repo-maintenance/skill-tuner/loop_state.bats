#!/usr/bin/env bats

# Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/loop_state.py
# Use cases:
# - init copies the whole skill directory (minus --skill-ignore patterns and __pycache__) into snapshot, kept and trial, and refuses a missing skill or a non-empty state directory
# - round keeps a trial that gains recall, restores trial from kept on a revert, and stops after a second consecutive revert
# - round numbers rounds from the ledger and refuses to run before init or before a baseline
# - baseline measures kept on dev; finish refuses a second holdout with exit 3 before measuring; init refuses a state directory inside the target
# - round refuses a trial that changed a file outside SKILL.md and references/; finish writes back only those and keeps target files that --skill-ignore left out of the copies
# - round exits 2 after a stop, and exits 2 without a ledger entry when fewer runs finished than requested
# - baseline and finish exit 2 without a ledger entry when a run failed twice
# - baseline passes the judge command, judge model and repeats to run_arms and measures task fixtures with rubric items
# - finish copies the kept skill into the target only when the holdout decision is keep, and leaves the target untouched otherwise

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    LOOP="${ROOT}/.apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/loop_state.py"
    W="${BATS_TEST_TMPDIR}"
    mkdir -p "${W}/fix/dev/a" "${W}/fix/holdout/c" "${W}/target/references"
    printf 'package a\n\nvar x = 1\n' > "${W}/fix/dev/a/a.go.txt"
    printf 'package c\n\nvar y = 1\n' > "${W}/fix/holdout/c/c.go.txt"
    cat > "${W}/fix/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "a", "split": "dev", "kind": "seeded", "file": "dev/a/a.go.txt", "length": 3, "defects": [{"id": "D1", "lines": [[3, 3]]}]},
  {"id": "c", "split": "holdout", "kind": "seeded", "file": "holdout/c/c.go.txt", "length": 3, "defects": [{"id": "D2", "lines": [[3, 3]]}]}
]}
JSON
    echo 'rule A' > "${W}/target/SKILL.md"
    echo 'ref' > "${W}/target/references/r.md"
    # Stub executor: finds the defects only when the arm's SKILL.md contains the word GOOD.
    cat > "${W}/stub.sh" << 'STUB'
#!/usr/bin/env bash
skill_dir="$1"; prompt="$2"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
if [[ -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ]]; then exit 1; fi
if grep -q GOOD "${skill_dir}/SKILL.md" 2> /dev/null; then
    echo '{"findings":[{"fixture":"a","line":3,"snippet":"var x = 1","summary":"x"},{"fixture":"c","line":3,"snippet":"var y = 1","summary":"y"}]}' > "${out}"
else
    echo '{"findings":[]}' > "${out}"
fi
STUB
    chmod +x "${W}/stub.sh"
    STATE="${W}/state"
    set_opts
}

loop() {
    python3 "${LOOP}" "$1" --state "${STATE}" "${@:2}"
}

set_opts() {
    OPTS=(--fixtures "${W}/fix/fixtures.json" --runs 2 --executor-cmd "${W}/stub.sh {skill_dir} {prompt}")
}

decision() {
    python3 -c 'import json,sys; print(json.loads(sys.argv[1].splitlines()[-1])[sys.argv[2]])' "${output}" "$1"
}

ready() {
    loop init --target "${W}/target"
    loop baseline "${OPTS[@]}"
}

@test "baseline and finish exit 2 without a holdout entry when a run failed twice" {
    loop init --target "${W}/target"
    export STUB_FAIL_MATCH=r2.json
    run loop baseline "${OPTS[@]}"
    [ "$status" -eq 2 ]
    unset STUB_FAIL_MATCH
    loop baseline "${OPTS[@]}"
    export STUB_FAIL_MATCH=r2.json
    run loop finish "${OPTS[@]}"
    [ "$status" -eq 2 ]
    [ ! -s "${STATE}/ledger.jsonl" ]
    [ "$(cat "${W}/target/SKILL.md")" = "rule A" ]
}

@test "baseline measures kept on dev and exits 2 before init" {
    run loop baseline "${OPTS[@]}"
    [ "$status" -eq 2 ]
    loop init --target "${W}/target"
    run loop baseline "${OPTS[@]}"
    [ "$status" -eq 0 ]
    [ -f "${STATE}/metrics_kept_dev.json" ]
}

@test "finish applies the kept skill to the target when the holdout decision is keep" {
    ready
    echo 'rule A GOOD' > "${STATE}/trial/SKILL.md"
    loop round "${OPTS[@]}"
    run loop finish "${OPTS[@]}"
    [ "$status" -eq 0 ]
    [ "$(decision decision)" = "keep" ]
    [ "$(decision applied)" = "True" ]
    grep -q GOOD "${W}/target/SKILL.md"
    [ -f "${W}/target/references/r.md" ]
}

@test "finish exits 3 before measuring when the holdout was already used" {
    ready
    run loop finish "${OPTS[@]}"
    [ "$status" -eq 0 ]
    cp "${STATE}/metrics_final_holdout.json" "${W}/before.json"
    echo 'rule A GOOD' > "${STATE}/kept/SKILL.md"
    run loop finish "${OPTS[@]}"
    [ "$status" -eq 3 ]
    cmp "${STATE}/metrics_final_holdout.json" "${W}/before.json"
}

@test "finish keeps target files that --skill-ignore left out of the copies" {
    echo png > "${W}/target/references/fig.png"
    loop init --target "${W}/target" --skill-ignore '*.png'
    loop baseline "${OPTS[@]}"
    echo 'rule A GOOD' > "${STATE}/trial/SKILL.md"
    loop round "${OPTS[@]}"
    run loop finish "${OPTS[@]}"
    [ "$status" -eq 0 ]
    [ "$(decision applied)" = "True" ]
    [ -f "${W}/target/references/fig.png" ]
    grep -q GOOD "${W}/target/SKILL.md"
}

@test "finish leaves the target untouched when the holdout decision is not keep" {
    ready
    run loop finish "${OPTS[@]}"
    [ "$status" -eq 0 ]
    [ "$(decision applied)" = "False" ]
    [ "$(cat "${W}/target/SKILL.md")" = "rule A" ]
}

@test "init copies scripts and leaves out --skill-ignore patterns and __pycache__" {
    mkdir -p "${W}/target/scripts/__pycache__" "${W}/target/assets"
    echo x > "${W}/target/scripts/t.py"
    echo x > "${W}/target/scripts/__pycache__/t.pyc"
    echo x > "${W}/target/assets/a.md"
    run loop init --target "${W}/target" --skill-ignore assets
    [ "$status" -eq 0 ]
    for d in snapshot kept trial; do
        [ -f "${STATE}/${d}/scripts/t.py" ]
        [ ! -e "${STATE}/${d}/scripts/__pycache__" ]
        [ ! -e "${STATE}/${d}/assets" ]
    done
}

@test "init copies the skill into snapshot, kept and trial" {
    run loop init --target "${W}/target"
    [ "$status" -eq 0 ]
    for d in snapshot kept trial; do
        [ "$(cat "${STATE}/${d}/SKILL.md")" = "rule A" ]
        [ -f "${STATE}/${d}/references/r.md" ]
    done
}

@test "init exits 2 for a missing skill and for a non-empty state directory" {
    run loop init --target "${W}/nope"
    [ "$status" -eq 2 ]
    mkdir -p "${STATE}"
    echo x > "${STATE}/file"
    run loop init --target "${W}/target"
    [ "$status" -eq 2 ]
}

@test "init exits 2 when the state directory is inside the target" {
    run loop init --target "${W}/target" --state "${W}/target/references/st"
    [ "$status" -eq 2 ]
    [ ! -e "${W}/target/references/st" ]
}

@test "round exits 2 and records nothing when a different number of runs finished than requested" {
    ready
    echo 'rule A GOOD' > "${STATE}/trial/SKILL.md"
    export STUB_FAIL_MATCH=r2.json
    run loop round "${OPTS[@]}"
    [ "$status" -eq 2 ]
    [[ ${output} == *"1 of 2 runs finished"* ]]
    [ ! -s "${STATE}/ledger.jsonl" ]
}

@test "round exits 2 before init and before a baseline" {
    run loop round "${OPTS[@]}"
    [ "$status" -eq 2 ]
    loop init --target "${W}/target"
    run loop round "${OPTS[@]}"
    [ "$status" -eq 2 ]
}

@test "round exits 2 once the loop has stopped" {
    ready
    for _ in 1 2 3; do
        echo 'rule A' > "${STATE}/trial/SKILL.md"
        run loop round "${OPTS[@]}"
    done
    [ "$status" -eq 2 ]
    [[ ${output} == *"already stopped"* ]]
}

@test "round exits 2 when the trial changed a file outside SKILL.md and references" {
    ready
    mkdir -p "${STATE}/trial/scripts"
    echo x > "${STATE}/trial/scripts/t.py"
    run loop round "${OPTS[@]}"
    [ "$status" -eq 2 ]
    [ ! -s "${STATE}/ledger.jsonl" ]
}

@test "round keeps a trial that gains recall and makes it the new kept state" {
    ready
    echo 'rule A GOOD' > "${STATE}/trial/SKILL.md"
    run loop round "${OPTS[@]}"
    [ "$status" -eq 0 ]
    [ "$(decision decision)" = "keep" ]
    [ "$(decision round)" = "1" ]
    grep -q GOOD "${STATE}/kept/SKILL.md"
}

@test "round restores trial from kept on a revert and numbers the next round from the ledger" {
    ready
    echo 'rule A GOOD' > "${STATE}/trial/SKILL.md"
    loop round "${OPTS[@]}"
    echo 'rule A' > "${STATE}/trial/SKILL.md"
    run loop round "${OPTS[@]}"
    [ "$status" -eq 0 ]
    [ "$(decision decision)" = "revert" ]
    [ "$(decision round)" = "2" ]
    grep -q GOOD "${STATE}/trial/SKILL.md"
    grep -q GOOD "${STATE}/kept/SKILL.md"
}

@test "round stops after a second consecutive revert and restores trial from kept" {
    ready
    echo 'rule A GOOD' > "${STATE}/trial/SKILL.md"
    loop round "${OPTS[@]}"
    for _ in 1 2; do
        echo 'rule A' > "${STATE}/trial/SKILL.md"
        run loop round "${OPTS[@]}"
    done
    [ "$(decision decision)" = "stop" ]
    grep -q GOOD "${STATE}/trial/SKILL.md"
}

@test "baseline passes the judge options and measures task fixtures with rubric items" {
    mkdir -p "${W}/fix/dev/t1/in"
    printf 'seed\n' > "${W}/fix/dev/t1/in/seed.txt"
    cat > "${W}/fix/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "t1", "split": "dev", "kind": "task", "prompt": "make the file", "inputs": "dev/t1/in",
   "assertions": [{"id": "t1-A1", "type": "file_exists", "path": "seed.txt"}],
   "rubric": [{"id": "t1-R1", "text": "clear"}]}
]}
JSON
    cat > "${W}/task_stub.sh" << 'STUB'
#!/usr/bin/env bash
out="$(grep -A1 'to this file:' <<< "$1" | tail -1)"
echo done > "${out}"
STUB
    cat > "${W}/judge_stub.sh" << 'STUB'
#!/usr/bin/env bash
out="$(grep -o 'JSON file to [^ ]*' <<< "$1" | cut -d' ' -f4)"
echo '{"items":[{"id":"t1-R1","pass":true}]}' > "${out}"
STUB
    chmod +x "${W}/task_stub.sh" "${W}/judge_stub.sh"
    loop init --target "${W}/target"
    run loop baseline --fixtures "${W}/fix/fixtures.json" --runs 2 --model exec-m \
        --executor-cmd "${W}/task_stub.sh {prompt} {model}" --judge-cmd "${W}/judge_stub.sh {prompt} {model}" --judge-model judge-m
    [ "$status" -eq 0 ]
    run jq -e '.rubric_hits["t1-R1"] == 2 and .defect_hits["t1-A1"] == 2' "${STATE}/metrics_kept_dev.json"
    [ "$status" -eq 0 ]
}
