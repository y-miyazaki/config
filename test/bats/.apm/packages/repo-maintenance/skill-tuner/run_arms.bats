#!/usr/bin/env bats

# Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/run_arms.py
# Use cases:
# - runs every arm the requested number of times on one split and writes one metrics file per arm
# - exits 2 when no run produces any findings file
# - copies only the requested split's fixture sources, without the .txt suffix, and the skill's SKILL.md and references
# - runs a run whose findings file is missing once more and reports runs that still fail under missing
# - starts each invocation with empty findings directories so earlier runs are never scored again
# - rejects a missing skill directory, a duplicate or unnamed arm, an empty split, a non-positive run count, a duplicate or path-like fixture id, a missing id or file, a path-like arm name and a fixture path outside the fixtures directory with exit 2
# - fills the model and path placeholders of the executor command and rejects a command that cannot pass {prompt} or holds an unknown placeholder or an unescaped brace with exit 2
# - prints a WARN line on stderr when an executor fails without writing its findings file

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
