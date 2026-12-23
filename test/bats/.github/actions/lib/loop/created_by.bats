#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/lib/loop/created_by.sh
#
# Use cases:
# - created_by_format_compact_tokens formats small, K, and M scales
# - created_by_usage_cache_label reports cache read and write counts and stays empty without cache traffic
# - created_by_usage_model_label labels each role when models differ and falls back to the models array
# - created_by_usage_tokens_label prints In/Out with an em dash for a missing side, and nothing without usage
# - created_by_usage_rounds_label counts maker and checker sessions and rejections from the final verdict

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/created_by.sh"
}

@test "created_by_format_compact_tokens formats small K and M scales" {
    run created_by_format_compact_tokens 17
    [ "$status" -eq 0 ]
    [ "$output" = "17" ]
    run created_by_format_compact_tokens 100000
    [ "$status" -eq 0 ]
    [ "$output" = "100K" ]
    run created_by_format_compact_tokens 1200000
    [ "$status" -eq 0 ]
    [ "$output" = "1.2M" ]
}

@test "created_by_usage_cache_label reports cache read and write counts" {
    run created_by_usage_cache_label '{"cache_read_tokens":250000,"cache_write_tokens":30000}'
    [ "$status" -eq 0 ]
    [ "$output" = "read 250K, write 30K" ]
}

@test "created_by_usage_cache_label stays empty without cache traffic or valid json" {
    run created_by_usage_cache_label '{"cache_read_tokens":0,"cache_write_tokens":0}'
    [ -z "$output" ]
    run created_by_usage_cache_label 'not json'
    [ -z "$output" ]
    run created_by_usage_cache_label ''
    [ -z "$output" ]
}

@test "created_by_usage_rounds_label counts rejections from the final verdict" {
    local usage='{"sessions":[{"role":"maker"},{"role":"checker"},{"role":"maker"},{"role":"checker"}]}'
    run created_by_usage_rounds_label "${usage}" "APPROVE"
    [ "$output" = "maker 2, checker 2, rejected 1" ]
    run created_by_usage_rounds_label "${usage}" "REJECT"
    [ "$output" = "maker 2, checker 2, rejected 2" ]
}

@test "created_by_usage_rounds_label stays empty without maker or checker sessions" {
    run created_by_usage_rounds_label '{"sessions":[]}' "APPROVE"
    [ -z "$output" ]
    run created_by_usage_rounds_label '' "APPROVE"
    [ -z "$output" ]
}

@test "created_by_usage_model_label labels each role when models differ and falls back to the models array" {
    run created_by_usage_model_label '{"models":["claude-opus-5","claude-sonnet-5"],"sessions":[{"role":"maker","model":"claude-sonnet-5"},{"role":"checker","model":"claude-opus-5"}]}'
    [ "$output" = "maker=claude-sonnet-5 checker=claude-opus-5" ]
    run created_by_usage_model_label '{"models":["claude-opus-5","claude-sonnet-5"]}'
    [ "$output" = "claude-opus-5, claude-sonnet-5" ]
    run created_by_usage_model_label 'not-json'
    [ -z "$output" ]
}

@test "created_by_usage_tokens_label prints In/Out with an em dash for a missing side" {
    run created_by_usage_tokens_label '{"total_input_tokens":58,"total_output_tokens":15000}'
    [ "$output" = "58/15K" ]
    run created_by_usage_tokens_label '{"total_output_tokens":100}'
    [ "$output" = "—/100" ]
    run created_by_usage_tokens_label ''
    [ -z "$output" ]
}
