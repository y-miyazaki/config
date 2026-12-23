#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/loop-execute/lib/internal/rejections.sh

# Use cases:
# - rejections_append_open adds structured entry
# - rejections_format_open_for_prompt renders markdown
# - rejections_record_structured writes attempt artifacts
# - rejections_resolve_open closes only the rejections with the given issue and refreshes the feedback

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/loop-execute/lib/internal/_init.sh"
    OPEN_REJECTIONS_JSON='[]'
    REJECT_FEEDBACK=""
}

@test "rejections_append_open adds structured entry" {
    rejections_append_open 1 "docs/a.md" "wrong scope" "fix heading"
    length=$(jq 'length' <<< "${OPEN_REJECTIONS_JSON}")
    [ "${length}" -eq 1 ]
    issue=$(jq -r '.[0].issue' <<< "${OPEN_REJECTIONS_JSON}")
    [ "${issue}" = "wrong scope" ]
    files=$(jq -r '.[0].files | join(",")' <<< "${OPEN_REJECTIONS_JSON}")
    [ "${files}" = "docs/a.md" ]
}

@test "rejections_format_open_for_prompt renders markdown" {
    OPEN_REJECTIONS_JSON='[{"attempt":2,"files":["docs/a.md"],"issue":"typo","fix":"correct title"}]'
    output=$(rejections_format_open_for_prompt)
    [[ ${output} == *"### Attempt 2"* ]]
    [[ ${output} == *"docs/a.md"* ]]
    [[ ${output} == *"typo"* ]]
}

@test "rejections_record_structured writes attempt artifacts" {
    attempt_dir=$(mktemp -d)
    rejections_record_structured "${attempt_dir}" 3 "docs/a.md" "issue text" "fix text" "summary line"
    [ "$(cat "${attempt_dir}/verdict")" = "REJECT" ]
    [ "$(cat "${attempt_dir}/reason")" = "summary line" ]
    [ "$(cat "${attempt_dir}/reject-issue")" = "issue text" ]
    [[ ${REJECT_FEEDBACK} == *"issue text"* ]]
    rm -rf "${attempt_dir}"
}

@test "rejections_resolve_open closes only the rejections with the given issue and refreshes the feedback" {
    rejections_append_open 1 "a.md" "${REJECTIONS_ISSUE_REPORT_FORMAT}" "emit sections"
    rejections_append_open 2 "b.md" "wrong scope" "fix scope"
    rejections_resolve_open "${REJECTIONS_ISSUE_REPORT_FORMAT}"
    [ "$(jq 'length' <<< "${OPEN_REJECTIONS_JSON}")" -eq 1 ]
    [ "$(jq -r '.[0].issue' <<< "${OPEN_REJECTIONS_JSON}")" = "wrong scope" ]
    [[ ${REJECT_FEEDBACK} == *"wrong scope"* ]]
    [[ ${REJECT_FEEDBACK} != *"emit sections"* ]]

    rejections_resolve_open "no such issue"
    [ "$(jq 'length' <<< "${OPEN_REJECTIONS_JSON}")" -eq 1 ]

    rejections_resolve_open "wrong scope"
    [ "${OPEN_REJECTIONS_JSON}" = "[]" ]
    [ -z "${REJECT_FEEDBACK}" ]
}
