#!/usr/bin/env bats

# Tests for docs/explanation/loop-engineering/loop-event-matrix.md
#
# Use cases:
# - every on-loop-* workflow has a row in the start-method table
# - every trigger a workflow declares is marked run or if in the matrix, and the matrix marks no other trigger
# - every event row names a loop and a known mark, and fills the condition and the way to get it done
# - no event has two rows for one loop in the same table
# - no Issue, PR or comment event lets a Bot or an untrusted person start a loop at once
# - the schedule times equal the cron lines, and no other workflow shows a time
# - every on-ci-* / on-cd-* workflow is watched by ci-sweeper or listed in its header with a reason, never both
# - the design doc, the matrix and every workflow design doc link to each other, so a change can be followed in both directions
# - every conclusion the ci-sweeper job admits is the set its detect script counts as failed
# - the outcome table holds exactly the outcomes of the specification, with the delivered value of outcome.sh

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
    DOC="${ROOT}/docs/explanation/loop-engineering/loop-event-matrix.md"
    SWEEPER="${ROOT}/.github/workflows/on-loop-ci-sweeper.yaml"
    WORKFLOWS="${ROOT}/.github/workflows"
}

# declared_triggers: Print "<workflow> <event[.type]>" for each trigger in the on: block of every on-loop-* workflow.
# schedule, workflow_dispatch and repository_dispatch have no activity type that GitHub defines.
declared_triggers() {
    local file
    for file in "${WORKFLOWS}"/on-loop-*.yaml; do
        awk -v wf="$(basename "${file}" .yaml)" '
            /^on:/ { on = 1; next }
            on && /^[a-z]/ { exit }
            !on { next }
            { sub(/ *#.*/, "") }
            /^  [a-z_]+:/ {
                event = $1; sub(/:.*/, "", event); types = 0
                plain = (event == "schedule" || event ~ /_dispatch$/)
                if (plain) print wf, event
                next
            }
            plain { next }
            /^    types: *\[/ {
                line = $0; gsub(/.*\[|\].*|,/, " ", line)
                n = split(line, t, " ")
                for (i = 1; i <= n; i++) print wf, event "." t[i]
                next
            }
            /^    types:/ { types = 1; next }
            types && /^      - / { print wf, event "." $2; next }
            { types = 0 }
        ' "${file}"
    done | sort -u
}

# event_rows: Print "<section>|<event>|<loop>|<marks>|<condition>|<way>|<ok or bad>" for each loop of each row of the event tables.
# <marks> holds one mark, or "<trusted person>/<anyone else>/<Bot>" in a table that splits the result by actor.
event_rows() {
    awk -F' *[|] *' '
        /^## / { section = $0; next }
        /^\| Event / { on = 1; split_by = ($4 == "Trusted person"); next }
        !/^\|/ { on = 0; next }
        on && !/^\| -/ {
            marks = split_by ? $4 "/" $5 "/" $6 : $4
            c = split_by ? 7 : 5
            n = split($3, loops, ", ")
            for (i = 1; i <= n; i++) {
                gsub(/`/, "", loops[i])
                print section "|" $2 "|" loops[i] "|" marks "|" $c "|" $(c + 1) "|" (NF == c + 2 ? "ok" : "bad")
            }
        }
    ' "${DOC}"
}

# matrix_triggers: Print "<workflow> <event[.type]>" for each run or if mark; the event is the first code span of the header or row
matrix_triggers() {
    {
        event_rows | awk -F'|' '$4 ~ /(^|\/)(run|if)(\/|$)/ { split($2, p, "`"); print $3, p[2] }'
        awk -F' *[|] *' '
            /^\| Workflow / { for (i = 3; i < NF; i++) { split($i, p, "`"); head[i] = p[2] } next }
            /^\| `on-loop-/ {
                wf = $2; gsub(/`/, "", wf)
                for (i = 3; i < NF; i++) if (($i == "run" || $i == "if") && head[i] != "") print wf, head[i]
            }
        ' "${DOC}"
    } | sort -u
}

@test "ci-sweeper job admits exactly the conclusions its detect script counts as failed" {
    local admitted script
    script="$(apm_skill_script_path ci-sweeper detect_ci_failures.sh)"
    admitted="$(grep -o "conclusion == '[a-z_]*'" "${SWEEPER}" | cut -d"'" -f2 | sort)"
    [ -n "${admitted}" ]
    [ "${admitted}" = \
        "$(grep '^FAILED_CONCLUSION_JQ=' "${script}" | grep -o '"[a-z_]*"' | tr -d '"' | sort)" ]
}

@test "design direction, matrix and workflow design docs link to each other" {
    local dir doc docs
    dir="$(dirname "${DOC}")"
    grep -q '(loop-engineering-design.md#' "${DOC}"
    grep -q '(loop-event-matrix.md)' "${dir}/loop-engineering-design.md"
    docs="$(find "${dir}/workflows" -name 'loop-*-workflow-design.md' -printf '%f\n' | sort)"
    [ -n "${docs}" ]
    [ "$(sed -n '/^## Start methods/,/^## Issue events/p' "${DOC}" | grep -o '(workflows/[^)]*)' | tr -d '()' | sed 's|.*/||' | sort)" = "${docs}" ]
    while read -r doc; do
        echo "no link back to the matrix: ${doc}"
        grep -q '(../loop-event-matrix.md' "${dir}/workflows/${doc}"
    done <<< "${docs}"
}

@test "every event row is complete and appears once per loop" {
    local rows
    rows="$(event_rows)"
    [ "$(grep -c . <<< "${rows}")" -gt 40 ]
    run awk -F'|' -v dir="${WORKFLOWS}" '
        $7 != "ok" || $5 == "" || $6 == "" || $4 !~ /^(run|if|next|no|—)(\/(run|if|next|no|—)\/(run|if|next|no|—))?$/ { print "incomplete: " $0 }
        (getline line < (dir "/" $3 ".yaml")) < 0 { print "unknown loop: " $0 }
        { close(dir "/" $3 ".yaml") }
        seen[$1, $2, $3]++ { print "twice: " $0 }
    ' <<< "${rows}"
    echo "${output}"
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "every on-ci and on-cd workflow is watched or excluded with a reason" {
    local all watched excluded
    all="$(find "${WORKFLOWS}" -maxdepth 1 -name 'on-c[id]-*.yaml' -printf '%f\n' | sed 's/\.yaml$//' | sort)"
    watched="$(sed -n 's/^      - \(on-c[id]-[a-z-]*\)$/\1/p' "${SWEEPER}" | sort)"
    excluded="$(sed -n 's/^#   - Not watched: \(on-c[id]-[a-z-]*\) (.\{1,\})$/\1/p' "${SWEEPER}" | sort)"
    [ -n "${watched}" ]
    [ -n "${excluded}" ]
    [ "$(printf '%s\n%s\n' "${watched}" "${excluded}" | sort)" = "${all}" ]
}

@test "every on-loop workflow has a row in the start-method table" {
    local expected
    expected="$(find "${WORKFLOWS}" -maxdepth 1 -name 'on-loop-*.yaml' -printf '%f\n' | sed 's/\.yaml$//' | sort)"
    [ "$(sed -n '/^## Start methods/,/^## Issue events/s/^| [^ A-Za-z]\(on-loop-[a-z-]*\)..*/\1/p' "${DOC}" | sort)" = "${expected}" ]
}

@test "matrix marks exactly the triggers that the workflows declare" {
    local declared
    declared="$(declared_triggers)"
    [ "$(grep -c . <<< "${declared}")" -gt 25 ]
    run diff <(printf '%s\n' "${declared}") <(matrix_triggers)
    echo "${output}"
    [ "$status" -eq 0 ]
}

@test "no Issue, PR or comment event starts a loop for a Bot or an untrusted person" {
    local rows
    rows="$(event_rows | grep -E '^## (Issue events|Events on a pull request of a person|Instructions on a pull request)[|]')"
    [ "$(grep -c . <<< "${rows}")" -gt 30 ]
    run awk -F'|' '{ n = split($4, m, "/"); if (n != 3 || m[2] ~ /^(run|if)$/ || m[3] ~ /^(run|if)$/) print }' <<< "${rows}"
    echo "${output}"
    [ "$status" -eq 0 ]
    [ -z "${output}" ]
}

@test "outcome table matches the specification and outcome_is_delivered" {
    # shellcheck disable=SC1091
    source "${ROOT}/.github/actions/lib/loop/outcome.sh"
    local rows outcome delivered expected
    rows="$(sed -n '/^## Outcomes and what a person sees/,/^## Matrices/s/^| [^ A-Za-z]\([a-z_]*\). *| \(yes\|no\) .*/\1 \2/p' "${DOC}")"
    expected="$(sed -n '/^### Outcome enum/,/^## /s/^| [^ A-Za-z]\([a-z_]*\). .*/\1/p' "${ROOT}/docs/reference/specification.md" | sort)"
    [ -n "${expected}" ]
    [ "$(cut -d' ' -f1 <<< "${rows}" | sort)" = "${expected}" ]
    while read -r outcome delivered; do
        if outcome_is_delivered "${outcome}"; then
            [ "${delivered}" = "yes" ]
        else
            [ "${delivered}" = "no" ]
        fi
    done <<< "${rows}"
}

@test "schedule times equal the cron lines of the workflows" {
    local days=(Sunday Monday Tuesday Wednesday Thursday Friday Saturday)
    local day expected="" file hour minute shown
    for file in "${WORKFLOWS}"/on-loop-*.yaml; do
        while read -r minute hour day; do
            [ "${day}" = "*" ] && day="Daily" || day="${days[${day}]}"
            expected+="$(basename "${file}" .yaml) ${day} $(printf '%02d:%02d' "$((10#${hour}))" "$((10#${minute}))")"$'\n'
        done < <(sed -n 's/^    - cron: "\([0-9]*\) \([0-9]*\) [*] [*] \([0-6*]\)"$/\1 \2 \3/p' "${file}")
    done
    # Every scheduled workflow has one cron line that the pattern reads
    [ "$(cut -d' ' -f1 <<< "${expected%$'\n'}")" = "$(declared_triggers | sed -n 's/ schedule$//p')" ]
    shown="$(sed -n 's/^| [^ A-Za-z]\(on-loop-[a-z-]*\). .*| \([A-Z][a-z]* [0-9][0-9]:[0-9][0-9]\) *|$/\1 \2/p' "${DOC}")"
    run diff <(printf '%s' "${expected}" | sort) <(sort <<< "${shown}")
    echo "${output}"
    [ "$status" -eq 0 ]
}
