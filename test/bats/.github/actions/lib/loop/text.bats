#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/lib/loop/text.sh
#
# Use cases:
# - text_split_csv trims whitespace, drops empty items and replaces the target array
# - text_split_csv yields an empty array for an empty string
# - text_truncate keeps short text unchanged
# - text_truncate cuts text to the maximum length

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/text.sh"

}

@test "text_split_csv trims whitespace, drops empty items and replaces the target array" {
    local -a items=("stale")

    text_split_csv " main, develop ,,release/* , " items

    [ "${#items[@]}" -eq 3 ]
    [ "${items[0]}" = "main" ]
    [ "${items[1]}" = "develop" ]
    [ "${items[2]}" = "release/*" ]
}

@test "text_split_csv yields an empty array for an empty string" {
    local -a items=("stale")

    text_split_csv "" items

    [ "${#items[@]}" -eq 0 ]
    text_split_csv " , ," items
    [ "${#items[@]}" -eq 0 ]
}

@test "text_truncate cuts text to the maximum length" {
    run text_truncate "abcdefgh" 3
    [ "$status" -eq 0 ]
    [ "$output" = "abc" ]
}

@test "text_truncate keeps short text unchanged" {
    run text_truncate "abc" 10
    [ "$status" -eq 0 ]
    [ "$output" = "abc" ]
}

@test "text_split_csv reads every line of a multi-line value" {
    local -a items=()

    text_split_csv $'a/**\nb/**,c/**\n' items

    [ "${#items[@]}" -eq 3 ]
    [ "${items[2]}" = "c/**" ]
}
