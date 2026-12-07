#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

bats_require_minimum_version 1.5.0
# Tests for .github/actions/loop-detect/lib/internal/items.sh

# Use cases:
# - items_extract fails on duplicate keys
# - items_extract fails on invalid key
# - items_extract returns nothing when items absent
# - items_extract returns empty array for empty items
# - items_extract returns compact items array
# - items_extract returns nothing when items is null
# - items_extract rejects newline / unicode / double colon / trailing colon keys
# - items_extract rejects non-object element and missing or non-string key
# - items_extract accepts a 64 char key and rejects 65 chars
# - items_result_json fails when context is not an object
# - items_result_json keeps only that item's context and adds key
# - items_result_json does not leak other items
# - items_target_key joins branch and key with a hash
# - items_order_by_last_run puts missing state first
# - items_order_by_last_run orders oldest first and is stable
# - items_order_by_last_run handles more items than fit one jq argument
# - items_check_key accepts valid keys
# - items_check_key rejects empty / double dot / leading dot / trailing dot / space / hash / over 64 chars

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-detect/lib/internal/_init.sh"
    ITEMS_TMP="$(mktemp -d)"
    export ITEMS_TMP
}

teardown() {
    rm -rf "${ITEMS_TMP}"
}

@test "items_extract fails on duplicate keys" {
    run --separate-stderr items_extract '{"items":[{"key":"issue:1"},{"key":"issue:1"}]}'
    [ "$status" -eq 1 ]
    [[ ${stderr} == *"::error::"* ]]
}

@test "items_extract fails on invalid key" {
    run --separate-stderr items_extract '{"items":[{"key":"a b"}]}'
    [ "$status" -eq 1 ]
    [[ ${stderr} == *"::error::"* ]]

    run --separate-stderr items_extract '{"items":[{"entity":{}}]}'
    [ "$status" -eq 1 ]
}

@test "items_extract returns compact items array" {
    run items_extract '{"items":[{"key":"issue:1","context":{"n":1}},{"key":"issue:2"}]}'
    [ "$status" -eq 0 ]
    [ "$output" = '[{"key":"issue:1","context":{"n":1}},{"key":"issue:2"}]' ]
}

@test "items_extract returns empty array for empty items" {
    run items_extract '{"items":[]}'
    [ "$status" -eq 0 ]
    [ "$output" = '[]' ]
}

@test "items_extract returns nothing when items absent" {
    run items_extract '{"issue_number":1}'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "items_extract returns nothing when items is null" {
    run items_extract '{"items":null}'
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "items_extract rejects newline / unicode / double colon / trailing colon keys" {
    local json
    for json in '{"items":[{"key":"a\nb"}]}' '{"items":[{"key":"é"}]}' '{"items":[{"key":"a::b"}]}' '{"items":[{"key":"a:"}]}'; do
        run --separate-stderr items_extract "${json}"
        [ "$status" -eq 1 ]
        [[ ${stderr} == *"::error::"* ]]
    done
}

@test "items_extract rejects non-object element and missing or non-string key" {
    local json
    for json in '{"items":["x"]}' '{"items":[{"context":{}}]}' '{"items":[{"key":1}]}'; do
        run --separate-stderr items_extract "${json}"
        [ "$status" -eq 1 ]
        [[ ${stderr} == *"::error::"* ]]
    done
}

@test "items_extract accepts a 64 char key and rejects 65 chars" {
    run items_extract "{\"items\":[{\"key\":\"$(printf 'a%.0s' {1..64})\"}]}"
    [ "$status" -eq 0 ]
    run items_extract "{\"items\":[{\"key\":\"$(printf 'a%.0s' {1..65})\"}]}"
    [ "$status" -eq 1 ]
}

@test "items_result_json fails when context is not an object" {
    run --separate-stderr items_result_json '{"key":"a","context":"x"}'
    [ "$status" -ne 0 ]
    [[ ${stderr} == *"::error::"* ]]
}

@test "items_result_json does not leak other items" {
    run items_result_json '{"key":"issue:1","context":{"issue_number":1},"items":[{"key":"issue:2"}]}'
    [ "$status" -eq 0 ]
    [[ $output != *"issue:2"* ]]
}

@test "items_result_json keeps only that item's context and adds key" {
    run items_result_json '{"key":"issue:1","entity":{"kind":"issue","number":1},"context":{"issue_number":1}}'
    [ "$status" -eq 0 ]
    [ "$output" = '{"status":"ok","skip":false,"result":{"issue_number":1,"key":"issue:1"}}' ]
}

@test "items_target_key joins branch and key with a hash" {
    run items_target_key main issue:123
    [ "$status" -eq 0 ]
    [ "$output" = 'integration:main#issue:123' ]
}

@test "items_order_by_last_run orders oldest first and is stable" {
    local state="${ITEMS_TMP}/state.json"
    cat > "${state}" << 'JSON'
{"targets":{
"integration:main#a":{"last_run":"2026-01-03T00:00:00Z"},
"integration:main#b":{"last_run":"2026-01-01T00:00:00Z"},
"integration:main#c":{"last_run":"2026-01-03T00:00:00Z"},
"integration:main#d":{"last_run":"2026-01-02T00:00:00Z"}}}
JSON
    run items_order_by_last_run "${state}" main '[{"key":"a"},{"key":"c"},{"key":"d"},{"key":"b"}]'
    [ "$status" -eq 0 ]
    [ "$(jq -c '[.[].key]' <<< "$output")" = '["b","d","a","c"]' ]
}

@test "items_order_by_last_run handles more items than fit one jq argument" {
    local state="${ITEMS_TMP}/state.json"
    local items pad
    pad="$(printf 'k%.0s' {1..60})"
    echo '{"targets":{}}' > "${state}"
    items="$(jq -n -c --arg pad "${pad}" '[range(0; 1700)] | map({key: ($pad + (. | tostring))})')"
    run items_order_by_last_run "${state}" main "${items}"
    [ "$status" -eq 0 ]
    [ "$(jq -r 'length' <<< "$output")" -eq 1700 ]
}

@test "items_order_by_last_run puts missing state first" {
    local state="${ITEMS_TMP}/state.json"
    echo '{"targets":{"integration:main#a":{"last_run":"2026-01-01T00:00:00Z"}}}' > "${state}"
    run items_order_by_last_run "${state}" main '[{"key":"a"},{"key":"b"},{"key":"c"}]'
    [ "$status" -eq 0 ]
    [ "$(jq -c '[.[].key]' <<< "$output")" = '["b","c","a"]' ]
}

@test "items_check_key accepts issue:123" {
    run items_check_key "issue:123"
    [ "$status" -eq 0 ]
    run items_check_key "a.b-c_d"
    [ "$status" -eq 0 ]
    run items_check_key "$(printf 'a%.0s' {1..64})"
    [ "$status" -eq 0 ]
}

@test "items_check_key rejects empty / double dot / leading dot / trailing dot / space / hash / over 64 chars" {
    run items_check_key ""
    [ "$status" -eq 1 ]
    run items_check_key "a..b"
    [ "$status" -eq 1 ]
    run items_check_key ".a"
    [ "$status" -eq 1 ]
    run items_check_key "a."
    [ "$status" -eq 1 ]
    run items_check_key "é"
    [ "$status" -eq 1 ]
    run items_check_key "a b"
    [ "$status" -eq 1 ]
    run items_check_key "a#b"
    [ "$status" -eq 1 ]
    run items_check_key "$(printf 'a%.0s' {1..65})"
    [ "$status" -eq 1 ]
}
