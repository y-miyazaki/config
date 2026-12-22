#!/usr/bin/env bats

# Tests for .apm/packages/repo-maintenance/.apm/skills/skill-tuner/scripts/tally.py
# Use cases:
# - score counts per-defect hits, negative-fixture findings and off-target findings
# - score --split limits scoring to one split and reports lines beyond a fixture's length as unanchored; it rejects missing input, malformed JSON, bad findings and inconsistent fixtures with exit 2
# - decide keeps on a clear recall gain and reverts on a lost detection, more false positives or a tie
# - decide breaks a tie toward the shorter skill only without regressions, and stops after two reverts or past max rounds
# - decide keeps on a rubric pass-rate gain without lost recall, reverts on a rubric drop, ignores unstable rubric items and refuses mismatched rubric sets with exit 3
# - decide refuses a second holdout use, a repeated round, mismatched defect sets and unequal run counts with exit 3
# - decide refuses metrics judged with a different judge model or repeat count (exit 3)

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
    mkdir -p "${W}/findings"
    cat > "${W}/fixtures.json" << 'EOF'
{"fixtures": [
  {"id": "f1", "kind": "seeded", "defects": [{"id": "D1", "lines": [[10, 12]]}]},
  {"id": "f2", "kind": "seeded", "defects": [{"id": "D2", "lines": [[5, 6], [20, 22]]}]},
  {"id": "f3", "kind": "negative", "defects": []}
]}
EOF
}

# metrics <file> <recall> <d1> <d2> <negative_findings>
metrics() {
    cat > "$1" << EOF
{"runs": 5, "recall": $2, "defect_hits": {"D1": $3, "D2": $4}, "negative_findings": $5}
EOF
}

decide() {
    python3 "${TALLY}" decide --old "${W}/old.json" --new "${W}/new.json" \
        --old-bytes "${1:-1000}" --new-bytes "${2:-1000}" --phase "${3:-dev}" --round "${4:-1}" \
        --ledger "${W}/ledger.jsonl" --out "${W}/decision.json"
}

verdict() { python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["decision"])' "${W}/decision.json"; }

@test "decide accepts the last allowed round" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 5 0
    run python3 "${TALLY}" decide --old "${W}/old.json" --new "${W}/new.json" --old-bytes 1 --new-bytes 1 \
        --phase dev --round 8 --max-rounds 8 --ledger "${W}/ledger.jsonl" --out "${W}/decision.json"
    [ "$(verdict)" = "keep" ]
}

@test "decide does not keep on a recall gain just below 0.05" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.84 4 4 0
    run decide
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "revert" ]
}

@test "decide does not write the ledger when it fails" {
    metrics "${W}/old.json" 0.80 4 4 0
    echo '{"runs":5}' > "${W}/new.json"
    run decide
    [ ! -e "${W}/ledger.jsonl" ]
}

@test "decide exits 2 for round zero" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 5 0
    run decide 1000 1000 dev 0
    [ "$status" -eq 2 ]
}

@test "decide exits 2 when a ledger line is not an object and writes no decision" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 5 0
    echo '"x"' > "${W}/ledger.jsonl"
    run decide
    [ "$status" -eq 2 ]
    [ ! -e "${W}/decision.json" ]
}

@test "decide exits 2 when a metrics file lacks required keys" {
    metrics "${W}/old.json" 0.80 4 4 0
    echo '{"runs":5}' > "${W}/new.json"
    run decide
    [ "$status" -eq 2 ]
}

@test "decide exits 2 when defect_hits is empty or recall is not a number" {
    metrics "${W}/old.json" 0.80 4 4 0
    echo '{"runs":5,"recall":0.9,"defect_hits":{},"negative_findings":0}' > "${W}/new.json"
    run decide
    [ "$status" -eq 2 ]
    echo '{"runs":5,"recall":"high","defect_hits":{"D1":5,"D2":5},"negative_findings":0}' > "${W}/new.json"
    run decide
    [ "$status" -eq 2 ]
}

@test "decide exits 3 when old and new metrics have different run counts" {
    metrics "${W}/old.json" 0.80 4 4 0
    echo '{"runs":3,"recall":0.9,"defect_hits":{"D1":3,"D2":3},"negative_findings":0}' > "${W}/new.json"
    run decide
    [ "$status" -eq 3 ]
}

@test "decide exits 3 when the two metrics cover different defects" {
    metrics "${W}/old.json" 0.80 4 4 0
    echo '{"runs":5,"recall":0.9,"defect_hits":{"D1":5,"D9":5},"negative_findings":0}' > "${W}/new.json"
    run decide
    [ "$status" -eq 3 ]
}

@test "decide ignores the round limit for the holdout phase" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 5 0
    run python3 "${TALLY}" decide --old "${W}/old.json" --new "${W}/new.json" --old-bytes 1 --new-bytes 1 \
        --phase holdout --round 9 --max-rounds 8 --ledger "${W}/ledger.jsonl" --out "${W}/decision.json"
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "keep" ]
}

@test "decide keeps when negative findings fall by two without losing recall" {
    metrics "${W}/old.json" 0.80 4 4 3
    metrics "${W}/new.json" 0.80 4 4 1
    run decide
    [ "$(verdict)" = "keep" ]
}

@test "decide keeps when recall gains at least 0.05" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.85 5 4 0
    run decide
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "keep" ]
}

@test "decide on a tie does not keep a shorter skill that adds a false positive" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.80 4 4 1
    run decide 1000 900
    [ "$(verdict)" = "revert" ]
}

@test "decide on a tie keeps the skill that is 3 percent shorter" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.80 4 4 0
    run decide 1000 970
    [ "$(verdict)" = "keep" ]
}

@test "decide on a tie reverts when the skill is shorter by less than 3 percent" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.80 4 4 0
    run decide 1000 971
    [ "$(verdict)" = "revert" ]
}

@test "decide refuses a second holdout evaluation with exit 3" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 5 0
    run decide 1000 1000 holdout 1
    [ "$status" -eq 0 ]
    run decide 1000 1000 holdout 2
    [ "$status" -eq 3 ]
}

@test "decide refuses to record the same round twice with exit 3" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 5 0
    run decide 1000 1000 dev 1
    [ "$status" -eq 0 ]
    run decide 1000 1000 dev 1
    [ "$status" -eq 3 ]
}

@test "decide reverts when negative findings grow by two" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 4 2
    run decide
    [ "$(verdict)" = "revert" ]
}

@test "decide reverts when one defect loses two detections" {
    metrics "${W}/old.json" 0.80 5 3 0
    metrics "${W}/new.json" 0.90 5 1 0
    run decide
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "revert" ]
}

@test "decide stops on the second revert in a row" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.80 4 4 0
    run decide 1000 1000 dev 1
    [ "$(verdict)" = "revert" ]
    run decide 1000 1000 dev 2
    [ "$(verdict)" = "stop" ]
}

@test "decide stops past the maximum number of rounds" {
    metrics "${W}/old.json" 0.80 4 4 0
    metrics "${W}/new.json" 0.90 5 5 0
    run python3 "${TALLY}" decide --old "${W}/old.json" --new "${W}/new.json" --old-bytes 1 --new-bytes 1 \
        --phase dev --round 9 --max-rounds 8 --ledger "${W}/ledger.jsonl" --out "${W}/decision.json"
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "stop" ]
}

@test "decide tolerates a one-detection loss when recall gains" {
    metrics "${W}/old.json" 0.80 5 3 0
    metrics "${W}/new.json" 0.90 5 2 0
    run decide
    [ "$(verdict)" = "keep" ]
}

@test "score --split dev ignores holdout defects and their findings" {
    cat > "${W}/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "f1", "split": "dev", "kind": "seeded", "defects": [{"id": "D1", "lines": [[10, 12]]}]},
  {"id": "f2", "split": "holdout", "kind": "seeded", "defects": [{"id": "D2", "lines": [[5, 6]]}]},
  {"id": "f3", "split": "holdout", "kind": "negative", "defects": []}
]}
JSON
    echo '{"findings":[{"fixture":"f1","line":11},{"fixture":"f3","line":1}]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --split dev --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["recall"], sorted(m["defect_hits"]), m["negative_findings"])' "${W}/m.json"
    [ "$output" = "1.0 ['D1'] 0" ]
}

@test "score counts a line beyond the fixture length as unanchored, except on a negative fixture" {
    cat > "${W}/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "f1", "kind": "seeded", "length": 20, "defects": [{"id": "D1", "lines": [[10, 12]]}]},
  {"id": "f3", "kind": "negative", "length": 5, "defects": []}
]}
JSON
    echo '{"findings":[{"fixture":"f1","line":11},{"fixture":"f1","line":21},{"fixture":"f3","line":6},{"fixture":"f3","line":5}]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["unanchored"], m["negative_findings"], m["off_target"], m["defect_hits"]["D1"])' "${W}/m.json"
    [ "$output" = "1 2 0 1" ]
}

@test "score counts hits per defect, negative findings and off-target findings" {
    echo '{"findings":[{"fixture":"f1","line":11},{"fixture":"f2","line":21},{"fixture":"f3","line":1},{"fixture":"f1","line":99}]}' > "${W}/findings/r1.json"
    echo '{"findings":[{"fixture":"f1","line":10}]}' > "${W}/findings/r2.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["runs"], m["defect_hits"]["D1"], m["defect_hits"]["D2"], m["negative_findings"], m["off_target"], m["recall"])' "${W}/m.json"
    [ "$output" = "2 2 1 1 1 0.75" ]
}

@test "score exits 2 on a duplicate defect id" {
    echo '{"fixtures":[{"id":"f1","defects":[{"id":"D1","lines":[[1,2]]}]},{"id":"f2","defects":[{"id":"D1","lines":[[1,2]]}]}]}' > "${W}/fixtures.json"
    echo '{"findings":[]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
}

@test "score exits 2 on malformed findings JSON" {
    echo '{not json' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
}

@test "score exits 2 when a finding is not an object" {
    echo '{"findings":["a", null]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
}

@test "score exits 2 when a fixture length is not a positive integer" {
    echo '{"fixtures":[{"id":"f1","length":0,"defects":[{"id":"D1","lines":[[1,2]]}]}]}' > "${W}/fixtures.json"
    echo '{"findings":[]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
}

@test "score exits 2 when a negative fixture lists defects or an id repeats" {
    echo '{"findings":[]}' > "${W}/findings/r1.json"
    echo '{"fixtures":[{"id":"f1","kind":"negative","defects":[{"id":"D1","lines":[[1,2]]}]}]}' > "${W}/fixtures.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
    echo '{"fixtures":[{"id":"f1","defects":[{"id":"D1","lines":[[1,2]]}]},{"id":"f1","kind":"negative"}]}' > "${W}/fixtures.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
}

@test "score exits 2 when the findings directory has no files" {
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
}

@test "score exits 2 when the fixtures file is missing" {
    echo '{"findings":[]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/absent.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 2 ]
}

@test "score exits 2 when the output path cannot be written" {
    echo '{"findings":[]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/no/such/dir/m.json"
    [ "$status" -eq 2 ]
}

@test "score ignores a non-integer line instead of counting it as a hit" {
    echo '{"findings":[{"fixture":"f1","line":"11"},{"fixture":"f1","line":true}]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["defect_hits"]["D1"])' "${W}/m.json"
    [ "$output" = "0" ]
}

@test "score matches a snippet by substring only when it is long and unique" {
    printf 'x\nfoo(bar, baz)\ny := foo(bar, baz) + 1\nshort\nshort again\n' > "${W}/src.go.txt"
    cat > "${W}/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "f1", "kind": "seeded", "file": "src.go.txt", "length": 5, "defects": [{"id": "D1", "lines": [[3, 3]]}, {"id": "D2", "lines": [[4, 4]]}]}
]}
JSON
    echo '{"findings":[{"fixture":"f1","line":1,"snippet":"+ 1"},{"fixture":"f1","line":1,"snippet":"y := foo(bar, baz)"},{"fixture":"f1","line":4,"snippet":"short"},{"fixture":"f1","line":1,"snippet":"bar, baz)"}]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["snippet_resolved"], m["defect_hits"]["D1"], m["defect_hits"]["D2"])' "${W}/m.json"
    [ "$output" = "2 1 1" ]
}

@test "score picks the exact snippet match nearest to the reported line" {
    printf 'dup\nx\nx\ndup\n' > "${W}/src.go.txt"
    cat > "${W}/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "f1", "kind": "seeded", "file": "src.go.txt", "length": 4, "defects": [{"id": "D1", "lines": [[4, 4]]}]}
]}
JSON
    echo '{"findings":[{"fixture":"f1","line":3,"snippet":"dup"}]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["defect_hits"]["D1"])' "${W}/m.json"
    [ "$output" = "1" ]
}

@test "score resolves a finding's line from its snippet before matching" {
    printf 'a\nb\nbad := 1\nd\n' > "${W}/src.go.txt"
    cat > "${W}/fixtures.json" << 'JSON'
{"fixtures": [
  {"id": "f1", "kind": "seeded", "file": "src.go.txt", "length": 4, "defects": [{"id": "D1", "lines": [[3, 3]]}]}
]}
JSON
    echo '{"findings":[{"fixture":"f1","line":99,"snippet":"bad := 1"},{"fixture":"f1","line":2,"snippet":"not in file"}]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["snippet_resolved"], m["defect_hits"]["D1"], m["unanchored"])' "${W}/m.json"
    [ "$output" = "1 1 0" ]
}

@test "score treats range edges as inclusive and rejects a line just outside" {
    echo '{"findings":[{"fixture":"f1","line":12},{"fixture":"f2","line":7}]}' > "${W}/findings/r1.json"
    run python3 "${TALLY}" score --fixtures "${W}/fixtures.json" --findings "${W}/findings" --out "${W}/m.json"
    [ "$status" -eq 0 ]
    run python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["defect_hits"]["D1"], m["defect_hits"]["D2"], m["off_target"])' "${W}/m.json"
    [ "$output" = "1 0 1" ]
}

@test "unknown option exits 2 and help exits 0" {
    run python3 "${TALLY}" score --bogus
    [ "$status" -eq 2 ]
    run python3 "${TALLY}" --help
    [ "$status" -eq 0 ]
}

# rubric_metrics <file> <r1> <r2> <unstable json list>: five runs, one defect, two rubric items
rubric_metrics() {
    cat > "$1" << EOF
{"runs": 5, "recall": 0.6, "defect_hits": {"D1": 3}, "negative_findings": 0,
 "rubric_hits": {"R1": $2, "R2": $3}, "rubric_unstable": $4}
EOF
}

@test "decide keeps on a rubric pass-rate gain without lost recall" {
    rubric_metrics "${W}/old.json" 2 2 '[]'
    rubric_metrics "${W}/new.json" 3 3 '[]'
    run decide
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "keep" ]
}

@test "decide reverts on a rubric pass-rate drop and on an unchanged rubric without a shorter skill" {
    rubric_metrics "${W}/old.json" 3 3 '[]'
    rubric_metrics "${W}/new.json" 2 3 '[]'
    run decide
    [ "$(verdict)" = "revert" ]
    rm -f "${W}/ledger.jsonl"
    rubric_metrics "${W}/old.json" 3 3 '[]'
    rubric_metrics "${W}/new.json" 3 3 '[]'
    run decide
    [ "$(verdict)" = "revert" ]
}

@test "decide ignores rubric items that either measurement found unstable" {
    rubric_metrics "${W}/old.json" 3 1 '["R2"]'
    rubric_metrics "${W}/new.json" 3 5 '[]'
    run decide
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "revert" ]
}

@test "decide refuses metrics that cover different rubric items with exit 3" {
    rubric_metrics "${W}/old.json" 3 3 '[]'
    printf '%s\n' '{"runs": 5, "recall": 0.6, "defect_hits": {"D1": 3}, "negative_findings": 0, "rubric_hits": {"R1": 3}}' > "${W}/new.json"
    run decide
    [ "$status" -eq 3 ]
}

@test "decide accepts metrics with rubric items and no deterministic hits" {
    printf '%s\n' '{"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 1}}' > "${W}/old.json"
    printf '%s\n' '{"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 4}}' > "${W}/new.json"
    run decide
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "keep" ]
}

@test "decide keeps a recall gain even when the rubric pass rate fell" {
    printf '%s\n' '{"runs": 5, "recall": 0.5, "defect_hits": {"D1": 3}, "negative_findings": 0, "rubric_hits": {"R1": 5}}' > "${W}/old.json"
    printf '%s\n' '{"runs": 5, "recall": 0.8, "defect_hits": {"D1": 4}, "negative_findings": 0, "rubric_hits": {"R1": 4}}' > "${W}/new.json"
    run decide
    [ "$status" -eq 0 ]
    [ "$(verdict)" = "keep" ]
}

@test "decide refuses metrics judged with a different judge model with exit 3" {
    printf '%s\n' '{"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 1}, "judge_model": "a", "judge_repeats": 3}' > "${W}/old.json"
    printf '%s\n' '{"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 4}, "judge_model": "b", "judge_repeats": 3}' > "${W}/new.json"
    run decide
    [ "$status" -eq 3 ]
}

@test "decide refuses metrics judged with a different repeat count with exit 3" {
    printf '%s\n' '{"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 1}, "judge_model": "a", "judge_repeats": 3}' > "${W}/old.json"
    printf '%s\n' '{"runs": 5, "recall": 0.0, "defect_hits": {}, "negative_findings": 0, "rubric_hits": {"R1": 4}, "judge_model": "a", "judge_repeats": 5}' > "${W}/new.json"
    run decide
    [ "$status" -eq 3 ]
}
