#!/usr/bin/env bats

# Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/judge.py
# Use cases:
# - judges every run and rubric fixture the requested number of times and writes one verdict file per repeat
# - refuses a judge model that is unnamed or equal to the executor model, with exit 2
# - never names the arm and sends the task, the answer, the transcript tail, the files and the rubric to the judge
# - requests a missing or malformed verdict once more and reports verdicts that still fail under missing
# - rejects a command that cannot pass {prompt} or holds an unknown placeholder with exit 2
# - refuses a judge command without {model} and compares the judge and executor models ignoring case

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    JUDGE="${ROOT}/.apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/judge.py"
    W="${BATS_TEST_TMPDIR}"
    mkdir -p "${W}/fix" "${W}/runs/r1/t1" "${W}/runs/r2/t1"
    printf 'made\n' > "${W}/runs/r1/t1/made.txt"
    printf 'final answer text\n' > "${W}/runs/r1/t1.answer.txt"
    printf 'transcript text\n' > "${W}/runs/r1/t1.transcript.txt"
    printf 'second answer\n' > "${W}/runs/r2/t1.answer.txt"
    cat > "${W}/fix/fixtures.json" << 'EOF2'
{"fixtures": [
  {"id": "t1", "split": "dev", "kind": "task", "prompt": "do the task",
   "rubric": [{"id": "t1-R1", "text": "is clear"}, {"id": "t1-R2", "text": "is complete"}]},
  {"id": "t2", "split": "dev", "kind": "task", "prompt": "no rubric", "assertions": [{"id": "t2-A1", "type": "file_exists", "path": "x"}]}
]}
EOF2
    # Stub judge: records the prompt, then passes every rubric id (STUB_FAIL_MATCH makes calls for that path fail).
    cat > "${W}/stub.sh" << 'STUB'
#!/usr/bin/env bash
prompt="$1"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
[[ -n "${STUB_LOG:-}" ]] && printf '%s\n' "${prompt}" >> "${STUB_LOG}"
if [[ -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ]]; then exit 1; fi
if [[ "${STUB_BAD_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; echo 'not json' > "${out}"; exit 0; fi
echo '{"items":[{"id":"t1-R1","pass":true},{"id":"t1-R2","pass":false}]}' > "${out}"
STUB
    chmod +x "${W}/stub.sh"
}

judge() {
    python3 "${JUDGE}" --fixtures "${W}/fix/fixtures.json" --split dev --task-runs "${W}/runs" --out "${W}/judge" \
        --judge-cmd "${W}/stub.sh {prompt} {model}" --judge-model judge-m --executor-model exec-m "$@"
}

@test "judge writes one verdict file per run, fixture and repeat" {
    run judge
    [ "$status" -eq 0 ]
    [ -f "${W}/judge/r1/t1.j1.json" ]
    [ -f "${W}/judge/r2/t1.j3.json" ]
    [ ! -e "${W}/judge/r1/t2.j1.json" ]
    [[ $output == *'"judgments": 6'* ]]
    [[ $output == *'"missing": 0'* ]]
}

@test "judge honors --repeats" {
    run judge --repeats 1
    [ "$status" -eq 0 ]
    [ -f "${W}/judge/r1/t1.j1.json" ]
    [ ! -e "${W}/judge/r1/t1.j2.json" ]
}

@test "judge refuses an unnamed judge model and one equal to the executor model with exit 2" {
    run judge --judge-model exec-m
    [ "$status" -eq 2 ]
    [[ $output == *"must differ"* ]]
    run python3 "${JUDGE}" --fixtures "${W}/fix/fixtures.json" --split dev --task-runs "${W}/runs" --out "${W}/judge" \
        --judge-cmd "${W}/stub.sh {prompt}" --judge-model " " --executor-model exec-m
    [ "$status" -eq 2 ]
}

@test "judge prompt carries the evidence and the rubric but no arm name" {
    STUB_LOG="${W}/prompts.log" run judge --repeats 1
    [ "$status" -eq 0 ]
    grep -q "do the task" "${W}/prompts.log"
    grep -q "final answer text" "${W}/prompts.log"
    grep -q "transcript text" "${W}/prompts.log"
    grep -q "made.txt" "${W}/prompts.log"
    grep -q "t1-R2: is complete" "${W}/prompts.log"
    run grep -ci "bare\|current\|trial" "${W}/prompts.log"
    [ "$output" = "0" ]
}

@test "judge requests a malformed verdict once more and reports verdicts that still fail" {
    STUB_BAD_FIRST=1 run judge --repeats 1
    [ "$status" -eq 0 ]
    [[ $output == *'"missing": 0'* ]]
    STUB_FAIL_MATCH="r2/t1.j1.json" run judge --repeats 1
    [ "$status" -eq 0 ]
    [[ $output == *'"missing": 1'* ]]
    [ ! -e "${W}/judge/r2/t1.j1.json" ]
}

@test "judge rejects a command without {prompt} or with an unknown placeholder with exit 2" {
    run python3 "${JUDGE}" --fixtures "${W}/fix/fixtures.json" --split dev --task-runs "${W}/runs" --out "${W}/judge" \
        --judge-cmd "${W}/stub.sh" --judge-model judge-m --executor-model exec-m
    [ "$status" -eq 2 ]
    run python3 "${JUDGE}" --fixtures "${W}/fix/fixtures.json" --split dev --task-runs "${W}/runs" --out "${W}/judge" \
        --judge-cmd "${W}/stub.sh {prompt} {nope}" --judge-model judge-m --executor-model exec-m
    [ "$status" -eq 2 ]
}

@test "judge refuses a judge command without {model} and compares the models ignoring case" {
    run python3 "${JUDGE}" --fixtures "${W}/fix/fixtures.json" --split dev --task-runs "${W}/runs" --out "${W}/judge" \
        --judge-cmd "${W}/stub.sh {prompt}" --judge-model judge-m --executor-model exec-m
    [ "$status" -eq 2 ]
    [[ $output == *"{model}"* ]]
    run python3 "${JUDGE}" --fixtures "${W}/fix/fixtures.json" --split dev --task-runs "${W}/runs" --out "${W}/judge" \
        --judge-cmd "${W}/stub.sh {prompt} {model}" --judge-model " Exec-M" --executor-model exec-m
    [ "$status" -eq 2 ]
    [[ $output == *"differ"* ]]
}
