#!/usr/bin/env bats

# Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tasks.py
# Use cases:
# - task assertions are counted per run and per assertion through tally.py score, for every deterministic type
# - a failed guard assertion adds a negative finding instead of lowering a hit
# - a run with a missing answer or work copy fails its assertions instead of aborting the score
# - rubric items take the majority of the judge repeats and report the share of unanimous verdicts
# - a rubric item below the agreement limit is reported as unstable and left out of the rubric recall
# - unsafe paths, unknown types, bad regular expressions, duplicate ids and a missing judgment exit 2

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    TALLY="${ROOT}/.apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py"
    W="${BATS_TEST_TMPDIR}"
    mkdir -p "${W}/fix/dev/t1/in" "${W}/runs/r1/t1" "${W}/runs/r2/t1"
    printf 'seed\n' > "${W}/fix/dev/t1/in/seed.txt"
    cat > "${W}/fix/fixtures.json" << 'EOF2'
{"fixtures": [
  {"id": "t1", "split": "dev", "kind": "task", "prompt": "do the task", "inputs": "dev/t1/in",
   "assertions": [
     {"id": "t1-A1", "type": "file_exists", "path": "made.txt"},
     {"id": "t1-A2", "type": "file_contains", "path": "made.txt", "pattern": "^answer=4$"},
     {"id": "t1-A3", "type": "file_absent", "path": "junk.txt"},
     {"id": "t1-A4", "type": "output_matches", "pattern": "parse_args"},
     {"id": "t1-A5", "type": "transcript_matches", "pattern": "references/common-checklist\\.md"},
     {"id": "t1-A6", "type": "command_exits", "argv": ["test", "-f", "made.txt"]},
     {"id": "t1-G1", "type": "output_absent", "pattern": "helper", "guard": true}
   ]}
]}
EOF2
    # run 1 satisfies everything; run 2 misses most
    printf 'answer=4\n' > "${W}/runs/r1/t1/made.txt"
    printf 'it covers parse_args\n' > "${W}/runs/r1/t1.answer.txt"
    printf 'Read references/common-checklist.md\n' > "${W}/runs/r1/t1.transcript.txt"
    printf 'junk\n' > "${W}/runs/r2/t1/junk.txt"
    printf 'it covers helper only\n' > "${W}/runs/r2/t1.answer.txt"
    : > "${W}/runs/r2/t1.transcript.txt"
}

score() {
    python3 "${TALLY}" score --fixtures "${W}/fix/fixtures.json" --split dev --task-runs "${W}/runs" --out "${W}/m.json" "$@"
}

field() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(json.dumps(eval(sys.argv[2]),sort_keys=True))' "${W}/m.json" "$1"; }

@test "task assertions are counted per run and per assertion, and a failed guard is a negative finding" {
    run score
    [ "$status" -eq 0 ]
    [ "$(field 'd["defect_hits"]')" = '{"t1-A1": 1, "t1-A2": 1, "t1-A3": 1, "t1-A4": 1, "t1-A5": 1, "t1-A6": 1}' ]
    [ "$(field 'd["negative_findings"]')" = "1" ]
    [ "$(field 'd["runs"]')" = "2" ]
    [ "$(field 'd["recall"]')" = "0.5" ]
}

@test "a run with a missing answer or work copy fails its assertions without aborting" {
    rm -rf "${W}/runs/r1/t1" "${W}/runs/r1/t1.answer.txt"
    run score
    [ "$status" -eq 0 ]
    [ "$(field 'd["defect_hits"]["t1-A1"]')" = "0" ]
}

@test "rubric items take the majority of the repeats and report agreement" {
    python3 - "${W}" << 'PY'
import json, sys
fx = json.load(open(sys.argv[1] + "/fix/fixtures.json"))
fx["fixtures"][0]["rubric"] = [{"id": "t1-R1", "text": "clear"}, {"id": "t1-R2", "text": "complete"}]
json.dump(fx, open(sys.argv[1] + "/fix/fixtures.json", "w"))
for run, votes in (("r1", {"t1-R1": [True, True, True], "t1-R2": [True, False, True]}),
                   ("r2", {"t1-R1": [True, True, True], "t1-R2": [False, True, False]})):
    import os
    os.makedirs(f"{sys.argv[1]}/judge/{run}", exist_ok=True)
    for k in range(3):
        json.dump({"items": [{"id": i, "pass": v[k]} for i, v in votes.items()]},
                  open(f"{sys.argv[1]}/judge/{run}/t1.j{k + 1}.json", "w"))
PY
    run score --judgments "${W}/judge"
    [ "$status" -eq 0 ]
    [ "$(field 'd["rubric_hits"]')" = '{"t1-R1": 2, "t1-R2": 1}' ]
    [ "$(field 'd["rubric_agreement"]')" = '{"t1-R1": 1.0, "t1-R2": 0.0}' ]
    [ "$(field 'd["rubric_unstable"]')" = '["t1-R2"]' ]
    [ "$(field 'd["rubric_recall"]')" = "1.0" ]
}

@test "rubric items without judgments exit 2" {
    python3 - "${W}" << 'PY'
import json, sys
fx = json.load(open(sys.argv[1] + "/fix/fixtures.json"))
fx["fixtures"][0]["rubric"] = [{"id": "t1-R1", "text": "clear"}]
json.dump(fx, open(sys.argv[1] + "/fix/fixtures.json", "w"))
PY
    run score
    [ "$status" -eq 2 ]
    [[ $output == *"--judgments"* ]]
}

@test "unsafe paths, unknown types, bad regular expressions and duplicate ids exit 2" {
    local bad
    for bad in \
        's#"path": "made.txt"}#"path": "../made.txt"}#' \
        's#"type": "file_absent"#"type": "file_gone"#' \
        's#"^answer=4$"#"("#' \
        's#t1-A2#t1-A1#'; do
        cp "${W}/fix/fixtures.json" "${W}/fix/orig.json"
        sed -i "${bad}" "${W}/fix/fixtures.json"
        run score
        [ "$status" -eq 2 ]
        cp "${W}/fix/orig.json" "${W}/fix/fixtures.json"
    done
}

@test "a task id that is not one path component and a missing inputs directory exit 2" {
    python3 - "${W}" << 'PY'
import json, sys
p = sys.argv[1] + "/fix/fixtures.json"
fx = json.load(open(p))
fx["fixtures"][0]["id"] = "../victim"
json.dump(fx, open(p, "w"))
PY
    run score
    [ "$status" -eq 2 ]
    [[ $output == *"one path component"* ]]
    python3 - "${W}" << 'PY'
import json, sys
p = sys.argv[1] + "/fix/fixtures.json"
fx = json.load(open(p))
fx["fixtures"][0]["id"] = "t1"
fx["fixtures"][0]["inputs"] = "dev/missing"
json.dump(fx, open(p, "w"))
PY
    run score
    [ "$status" -eq 2 ]
    [[ $output == *"must be a directory"* ]]
}

@test "a duplicated id inside one judgment file counts as one vote" {
    python3 - "${W}" << 'PY'
import json, os, sys
w = sys.argv[1]
fx = json.load(open(w + "/fix/fixtures.json"))
fx["fixtures"][0]["rubric"] = [{"id": "t1-R1", "text": "clear"}]
json.dump(fx, open(w + "/fix/fixtures.json", "w"))
for run in ("r1", "r2"):
    os.makedirs(f"{w}/judge/{run}", exist_ok=True)
    items = {"j1": [{"id": "t1-R1", "pass": False}, {"id": "t1-R1", "pass": False}], "j2": [{"id": "t1-R1", "pass": True}],
             "j3": [{"id": "t1-R1", "pass": True}]}
    for k, v in items.items():
        json.dump({"items": v}, open(f"{w}/judge/{run}/t1.{k}.json", "w"))
PY
    run score --judgments "${W}/judge"
    [ "$status" -eq 0 ]
    [ "$(field 'd["rubric_hits"]["t1-R1"]')" = "2" ]
}
