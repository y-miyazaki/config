#!/usr/bin/env bats

# Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/run_arms.py
# Use cases:
# - runs every arm the requested number of times on one split and writes one metrics file per arm
# - exits 2 when no run produces any findings file
# - copies only the requested split's fixture sources, without the .txt suffix, and the whole skill directory (scripts and assets included) minus --skill-ignore patterns and __pycache__
# - runs a run whose findings file is missing once more and reports runs that still fail under missing
# - starts each invocation with empty findings directories so earlier runs are never scored again
# - rejects a missing skill directory, a duplicate or unnamed arm, an empty split, a non-positive run count, a duplicate or path-like fixture id, a missing id or file, a path-like arm name and a fixture path outside the fixtures directory with exit 2
# - fills the model and path placeholders of the executor command and rejects a command that cannot pass {prompt} or holds an unknown placeholder or an unescaped brace with exit 2
# - prints a WARN line on stderr when an executor fails without writing its findings file
# - runs task fixtures once per arm, run and fixture in a fresh work copy of the inputs, with the fixture prompt, and scores them
# - drops a task run whose answer is still missing after one more attempt and exits 2 when no run is left
# - judges rubric items with a separate model and refuses rubric fixtures without a judge command or with a judge model equal to the executor model
# - copies task inputs with the .txt suffix removed from name.ext.txt files only
# - requires {model} in the executor and judge commands, keeps dotfile names and existing files when stripping .txt from task inputs

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    RUN="${ROOT}/.apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/run_arms.py"
    W="${BATS_TEST_TMPDIR}"
    mkdir -p "${W}/fix/dev/a" "${W}/fix/holdout/b" "${W}/skill/references"
    printf 'package a\n\nvar x = 1\n' > "${W}/fix/dev/a/a.go.txt"
    printf 'package b\n' > "${W}/fix/holdout/b/b.go.txt"
    echo '# skill' > "${W}/skill/SKILL.md"
    echo '# ref' > "${W}/skill/references/r.md"
    cat > "${W}/fix/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "a", "split": "dev", "kind": "seeded", "file": "dev/a/a.go.txt", "defects": [{"id": "D1", "lines": [[3, 3]]}]},
  {"id": "b", "split": "holdout", "kind": "negative", "file": "holdout/b/b.go.txt", "defects": []}
]}
JSON
    # Stub executor: writes one finding to the path named in the prompt; STUB_FAIL_FIRST=1 fails each run's first call.
    cat > "${W}/stub.sh" << 'STUB'
#!/usr/bin/env bash
prompt="${*: -1}"
out="$(grep -o 'JSON file to [^ ]*' <<< "${prompt}" | cut -d' ' -f4)"
if [[ "${STUB_FAIL_ALWAYS:-}" == 1 || ( -n "${STUB_FAIL_MATCH:-}" && "${out}" == *"${STUB_FAIL_MATCH}" ) ]]; then exit 1; fi
if [[ "${STUB_FAIL_FIRST:-}" == 1 && ! -e "${out}.seen" ]]; then touch "${out}.seen"; exit 1; fi
echo '{"findings":[{"fixture":"a","line":1,"snippet":"var x = 1","summary":"x"}]}' > "${out}"
STUB
    chmod +x "${W}/stub.sh"
}

run_arms() {
    python3 "${RUN}" --fixtures "${W}/fix/fixtures.json" --work "${W}/work" --executor-cmd "${W}/stub.sh {prompt}" "$@"
}

@test "run_arms copies only the requested split and the skill files" {
    run run_arms --split dev --arm bare --arm "s=${W}/skill" --runs 1
    [ "$status" -eq 0 ]
    [ -f "${W}/work/fx/a/a.go" ]
    [ ! -e "${W}/work/fx/b" ]
    [ -f "${W}/work/skill_s/SKILL.md" ]
    [ -f "${W}/work/skill_s/references/r.md" ]
    [ ! -e "${W}/work/skill_bare" ]
}

@test "run_arms copies the whole skill directory and leaves out --skill-ignore patterns" {
    mkdir -p "${W}/skill/scripts/__pycache__" "${W}/skill/assets"
    printf 'x\n' > "${W}/skill/scripts/tool.py"
    printf 'x\n' > "${W}/skill/scripts/__pycache__/tool.pyc"
    printf 'x\n' > "${W}/skill/assets/t.md"
    run run_arms --split dev --arm "s=${W}/skill" --runs 1 --skill-ignore assets
    [ "$status" -eq 0 ]
    [ -f "${W}/work/skill_s/scripts/tool.py" ]
    [ ! -e "${W}/work/skill_s/scripts/__pycache__" ]
    [ ! -e "${W}/work/skill_s/assets" ]
    [ -f "${W}/work/skill_s/references/r.md" ]
}

@test "run_arms exits 2 for a duplicate arm, a skill arm without a directory and a missing skill directory" {
    run run_arms --split dev --arm bare --arm bare --runs 1
    [ "$status" -eq 2 ]
    run run_arms --split dev --arm other --runs 1
    [ "$status" -eq 2 ]
    run run_arms --split dev --arm "s=${W}/nope" --runs 1
    [ "$status" -eq 2 ]
}

@test "run_arms exits 2 for a duplicate fixture id" {
    echo '{"fixtures":[{"id":"a","split":"dev","file":"dev/a/a.go.txt","defects":[]},{"id":"a","split":"dev","file":"dev/a/a.go.txt","defects":[]}]}' > "${W}/fix/fixtures.json"
    run run_arms --split dev --arm bare --runs 1
    [ "$status" -eq 2 ]
}

@test "run_arms exits 2 for a fixture that escapes the fixtures directory or lacks an id or file" {
    echo secret > "${W}/outside.txt"
    echo '{"fixtures":[{"id":"a","split":"dev","file":"../outside.txt","defects":[]}]}' > "${W}/fix/fixtures.json"
    run run_arms --split dev --arm bare --runs 1
    [ "$status" -eq 2 ]
    echo '{"fixtures":[{"id":"../a","split":"dev","file":"dev/a/a.go.txt","defects":[]}]}' > "${W}/fix/fixtures.json"
    run run_arms --split dev --arm bare --runs 1
    [ "$status" -eq 2 ]
    echo '{"fixtures":[{"split":"dev","file":"dev/a/a.go.txt","defects":[]}]}' > "${W}/fix/fixtures.json"
    run run_arms --split dev --arm bare --runs 1
    [ "$status" -eq 2 ]
}

@test "run_arms exits 2 for a non-positive run count" {
    run run_arms --split dev --arm bare --runs 0
    [ "$status" -eq 2 ]
}

@test "run_arms exits 2 for an empty arm name and for an arm name with a path" {
    run run_arms --split dev --arm "=${W}/skill" --runs 1
    [ "$status" -eq 2 ]
    run run_arms --split dev --arm "../x=${W}/skill" --runs 1
    [ "$status" -eq 2 ]
}

@test "run_arms exits 2 for an unknown placeholder, a literal brace and an escaped prompt placeholder" {
    for tpl in "${W}/stub.sh {prompt} {foo}" "${W}/stub.sh {prompt} {\"a\":1}" "${W}/stub.sh {prompt} {}" "${W}/stub.sh {{prompt}}"; do
        run python3 "${RUN}" --fixtures "${W}/fix/fixtures.json" --work "${W}/work" --executor-cmd "${tpl}" --split dev --arm bare --runs 1
        [ "$status" -eq 2 ]
        [[ ${output} != *Traceback* ]]
    done
}

@test "run_arms exits 2 when no run produces a findings file" {
    export STUB_FAIL_ALWAYS=1
    run run_arms --split dev --arm bare --runs 2
    [ "$status" -eq 2 ]
}

@test "run_arms exits 2 when the executor command has no prompt placeholder" {
    run python3 "${RUN}" --fixtures "${W}/fix/fixtures.json" --work "${W}/work" --executor-cmd "${W}/stub.sh" --split dev --arm bare --runs 1
    [ "$status" -eq 2 ]
}

@test "run_arms exits 2 when the split has no fixtures" {
    echo '{"fixtures": []}' > "${W}/fix/fixtures.json"
    run run_arms --split dev --arm bare --runs 1
    [ "$status" -eq 2 ]
}

@test "run_arms fills the model and path placeholders of the executor command" {
    cat > "${W}/echo.sh" << 'ECHO'
#!/usr/bin/env bash
# args: model out_dir skill_dir prompt
printf '%s|%s\n' "$1" "$3" > "$2/args.txt"
out="$(grep -o 'JSON file to [^ ]*' <<< "$4" | cut -d' ' -f4)"
echo '{"findings":[]}' > "${out}"
ECHO
    chmod +x "${W}/echo.sh"
    run python3 "${RUN}" --fixtures "${W}/fix/fixtures.json" --work "${W}/work" --split dev --arm bare --arm "s=${W}/skill" --runs 1 \
        --model m1 --executor-cmd "${W}/echo.sh {model} {out_dir} {skill_dir} {prompt}"
    [ "$status" -eq 0 ]
    [ "$(cat "${W}/work/out_s/args.txt")" = "m1|${W}/work/skill_s" ]
    [ "$(cat "${W}/work/out_bare/args.txt")" = "m1|${W}/work/fx" ]
}

@test "run_arms passes an escaped literal brace through to the executor" {
    cat > "${W}/brace.sh" << 'BRACE'
#!/usr/bin/env bash
# args: literal prompt
[[ "$1" == '{"a":1}' ]] || exit 1
out="$(grep -o 'JSON file to [^ ]*' <<< "$2" | cut -d' ' -f4)"
echo '{"findings":[]}' > "${out}"
BRACE
    chmod +x "${W}/brace.sh"
    run python3 "${RUN}" --fixtures "${W}/fix/fixtures.json" --work "${W}/work" --split dev --arm bare --runs 1 \
        --executor-cmd "${W}/brace.sh '{{\"a\":1}}' {prompt}"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; print(json.loads(sys.argv[1].splitlines()[-1])["missing"])' "${output}"
    [ "$output" = "{}" ]
}

@test "run_arms reports runs that still fail under missing and scores the rest" {
    export STUB_FAIL_MATCH=r2.json
    run run_arms --split dev --arm bare --runs 2
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; s=json.loads(sys.argv[1].splitlines()[-1]); print(s["missing"], s["arms"]["bare"]["runs"])' "${output}"
    [ "$output" = "{'bare': 1} 1" ]
}

@test "run_arms retries a failed run once" {
    export STUB_FAIL_FIRST=1
    run run_arms --split dev --arm bare --runs 2
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; s=json.loads(sys.argv[1].splitlines()[-1]); print(s["missing"], s["arms"]["bare"]["runs"])' "${output}"
    [ "$output" = "{} 2" ]
}

@test "run_arms runs every arm the requested number of times and scores each arm" {
    run run_arms --split dev --arm bare --arm "s=${W}/skill" --runs 3
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; s=json.loads(sys.argv[1].splitlines()[-1]); print(s["arms"]["bare"]["runs"], s["arms"]["s"]["runs"], s["arms"]["s"]["recall"])' "${output}"
    [ "$output" = "3 3 1.0" ]
    [ -f "${W}/work/metrics_bare.json" ]
    [ -f "${W}/work/metrics_s.json" ]
}

@test "run_arms scores only the current invocation's runs" {
    run run_arms --split dev --arm bare --runs 3
    [ "$status" -eq 0 ]
    run run_arms --split dev --arm bare --runs 1
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; print(json.loads(sys.argv[1].splitlines()[-1])["arms"]["bare"]["runs"])' "${output}"
    [ "$output" = "1" ]
}

@test "run_arms warns on stderr when an executor fails without findings" {
    export STUB_FAIL_MATCH=r2.json
    run run_arms --split dev --arm bare --runs 2
    [ "$status" -eq 0 ]
    [[ ${output} == *"WARN: bare run 2: executor exited 1"* ]]
}

# task_fixtures: a dev task fixture with one input file
task_fixtures() {
    mkdir -p "${W}/fix/dev/t1/in"
    printf 'seed\n' > "${W}/fix/dev/t1/in/seed.txt"
    cat > "${W}/fix/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "t1", "split": "dev", "kind": "task", "prompt": "make the file", "inputs": "dev/t1/in",
   "assertions": [{"id": "t1-A1", "type": "file_exists", "path": "made.txt"},
                  {"id": "t1-A2", "type": "file_exists", "path": "seed.txt"}]}
]}
JSON
    # Stub task executor: creates made.txt in the work directory named in the prompt and writes the answer file.
    cat > "${W}/task_stub.sh" << 'STUB'
#!/usr/bin/env bash
prompt="${*: -1}"
dir="$(grep -A1 'Work only inside this directory' <<< "${prompt}" | tail -1)"
out="$(grep -A1 'to this file:' <<< "${prompt}" | tail -1)"
if [[ "${STUB_FAIL_ALWAYS:-}" == 1 ]]; then exit 1; fi
touch "${dir}/made.txt"
echo "answer for ${dir}" > "${out}"
STUB
    chmod +x "${W}/task_stub.sh"
}

# add_rubric: put one rubric item on the task fixture
add_rubric() {
    python3 - "${W}" << 'PYEOF'
import json, sys
p = sys.argv[1] + "/fix/fixtures.json"
fx = json.load(open(p))
fx["fixtures"][0]["rubric"] = [{"id": "t1-R1", "text": "clear"}]
json.dump(fx, open(p, "w"))
PYEOF
}

task_run_arms() {
    python3 "${RUN}" --fixtures "${W}/fix/fixtures.json" --work "${W}/work" --executor-cmd "${W}/task_stub.sh {model} {prompt}" "$@"
}

@test "run_arms runs task fixtures in a fresh work copy per arm and run and scores them" {
    task_fixtures
    run task_run_arms --split dev --arm bare --arm "s=${W}/skill" --runs 2 --model exec-m
    [ "$status" -eq 0 ]
    [ -f "${W}/work/task_bare/r2/t1/made.txt" ]
    [ -f "${W}/work/task_s/r1/t1/seed.txt" ]
    [ -f "${W}/work/task_s/r1/t1.answer.txt" ]
    [ -e "${W}/work/task_s/r1/t1.transcript.txt" ]
    [ ! -e "${W}/fix/dev/t1/in/made.txt" ]
    run jq -e '.runs == 2 and .recall == 1 and .defect_hits["t1-A1"] == 2' "${W}/work/metrics_s.json"
    [ "$status" -eq 0 ]
}

@test "run_arms drops task runs whose answer is still missing and exits 2 when none is left" {
    task_fixtures
    STUB_FAIL_ALWAYS=1 run task_run_arms --split dev --arm bare --runs 2 --model exec-m
    [ "$status" -eq 2 ]
    [[ $output == *"no run directories"* ]]
    [ ! -d "${W}/work/task_bare/r1" ]
}

@test "run_arms requires a judge command and a judge model that differs from the executor for rubric items" {
    task_fixtures
    add_rubric
    run task_run_arms --split dev --arm bare --runs 1 --model exec-m
    [ "$status" -eq 2 ]
    [[ $output == *"--judge-cmd"* ]]
    run task_run_arms --split dev --arm bare --runs 1 --model exec-m --judge-cmd "${W}/judge_stub.sh {prompt} {model}" --judge-model exec-m
    [ "$status" -eq 2 ]
    [[ $output == *"differ"* ]]
}

@test "run_arms judges rubric items with the judge command and reports the judge model" {
    task_fixtures
    add_rubric
    cat > "${W}/judge_stub.sh" << 'STUB'
#!/usr/bin/env bash
out="$(grep -o 'JSON file to [^ ]*' <<< "$1" | cut -d' ' -f4)"
echo '{"items":[{"id":"t1-R1","pass":true}]}' > "${out}"
STUB
    chmod +x "${W}/judge_stub.sh"
    run task_run_arms --split dev --arm bare --runs 2 --model exec-m --judge-cmd "${W}/judge_stub.sh {prompt} {model}" --judge-model judge-m
    [ "$status" -eq 0 ]
    [[ $output == *'"judge_model": "judge-m"'* ]]
    run jq -e '.rubric_hits["t1-R1"] == 2 and .rubric_recall == 1' "${W}/work/metrics_bare.json"
    [ "$status" -eq 0 ]
}

@test "run_arms copies task inputs with the .txt suffix removed from name.ext.txt only" {
    task_fixtures
    printf 'pkg\n' > "${W}/fix/dev/t1/in/main.go.txt"
    run task_run_arms --split dev --arm bare --runs 1 --model exec-m
    [ "$status" -eq 0 ]
    [ -f "${W}/work/task_bare/r1/t1/main.go" ]
    [ ! -e "${W}/work/task_bare/r1/t1/main.go.txt" ]
    [ -f "${W}/work/task_bare/r1/t1/seed.txt" ]
}

@test "run_arms requires {model} in the executor and judge commands and ignores case when comparing models" {
    task_fixtures
    add_rubric
    run python3 "${RUN}" --fixtures "${W}/fix/fixtures.json" --work "${W}/work" --executor-cmd "${W}/task_stub.sh {prompt}" \
        --split dev --arm bare --runs 1 --model exec-m --judge-cmd "${W}/judge_stub.sh {prompt} {model}" --judge-model judge-m
    [ "$status" -eq 2 ]
    [[ $output == *"--executor-cmd must pass {model}"* ]]
    run task_run_arms --split dev --arm bare --runs 1 --model Exec-M --judge-cmd "${W}/judge_stub.sh {prompt} {model}" --judge-model exec-m
    [ "$status" -eq 2 ]
    [[ $output == *"differ"* ]]
}

@test "run_arms keeps dotfile names and an existing file when stripping .txt from task inputs" {
    task_fixtures
    printf 'a\n' > "${W}/fix/dev/t1/in/.env.txt"
    printf 'new\n' > "${W}/fix/dev/t1/in/a.go.txt"
    printf 'old\n' > "${W}/fix/dev/t1/in/a.go"
    run task_run_arms --split dev --arm bare --runs 1 --model exec-m
    [ "$status" -eq 0 ]
    [ -f "${W}/work/task_bare/r1/t1/.env.txt" ]
    [ "$(cat "${W}/work/task_bare/r1/t1/a.go")" = "old" ]
}
