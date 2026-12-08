#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/github/.apm/skills/github-issue-triage/scripts/detect_issue.sh
#
# Use cases:
# - emits issue facts, handoff_key entity:issue:N, and result.entity.kind issue
# - skips triage:failed issues; a Bot actor or Bot comment is reported as result.gate.actor for the admission gate, not skipped here
# - reports result.gate.actor and result.gate.trigger.source (schedule, dispatch, webhook) for every run
# - the admission gate admits and refuses triage events by the same trust rule the caller's job if holds (trusted author, owner or author label, trusted commenter, no bot)
# - hydrates actor.association as the sender's association where the event carries it (comment author, Issue author on opened/reopened or when the sender wrote the Issue), empty otherwise
# - hydrates actor.repository_owner as whether the sender owns the repository (the gate trusts the owner; detect never synthesizes OWNER)
# - hydrates issue facts from GITHUB_EVENT_PATH and gh api
# - reports the Issue state as result.gate.entity only when the state is known
# - emits no dispatch_* fields for any event (autofix starts from its own intake)
# - rejects invalid input with structured errors

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DETECT_SCRIPT="$(apm_skill_script_path github-issue-triage detect_issue.sh)"
NO_DISPATCH_FIELDS='([.result | keys[] | select(startswith("dispatch_"))] == [])'

@test "reports a Bot actor as a gate fact instead of skipping" {
    run env ISSUE_NUMBER=1 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='[]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=dependabot ISSUE_ACTOR_TYPE=Bot \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .status == "ok" and .result.gate.actor == {login:"dependabot",type:"Bot",association:"",repository_owner:false} and .result.gate.trigger.source == "webhook"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "emits facts for human opened issue" {
    run env ISSUE_NUMBER=42 ISSUE_TITLE='Crash on save' ISSUE_BODY='steps' \
        ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.issue_number == 42' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "emits handoff_key entity:issue:N for human opened issue" {
    run env ISSUE_NUMBER=42 ISSUE_TITLE='Crash on save' ISSUE_BODY='steps' \
        ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.handoff_key == "entity:issue:42"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "emits result.entity.kind issue for human opened issue" {
    run env ISSUE_NUMBER=42 ISSUE_TITLE='Crash on save' ISSUE_BODY='steps' \
        ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.entity == {"kind": "issue"}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "emits result.entity.kind issue and no dispatch fields when triage:ready is labeled with autofix present" {
    run env ISSUE_NUMBER=12 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready","autofix"]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=labeled ISSUE_LABEL_NAME=triage:ready \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e ".result.entity.kind == \"issue\" and ${NO_DISPATCH_FIELDS}" <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports the event Issue state as the gate entity fact" {
    local event="${BATS_TEST_TMPDIR}/event.json"
    printf '%s' '{"action":"opened","issue":{"number":8,"title":"t","body":"b","state":"closed","labels":[{"name":"needs-triage"}]},"sender":{"login":"alice","type":"User"}}' > "${event}"
    run env GITHUB_EVENT_PATH="${event}" GITHUB_EVENT_NAME=issues bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.result.gate == {entity:{kind:"issue",number:8,state:"closed"},actor:{login:"alice",type:"User",association:"",repository_owner:false},trigger:{source:"webhook"}}' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "omits the Issue state from the gate entity when it is not known" {
    run env ISSUE_NUMBER=42 ISSUE_TITLE='Crash on save' ISSUE_BODY='steps' \
        ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.entity == {kind:"issue",number:42} and .result.gate.actor.login == "alice"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports the trigger source: schedule, dispatch and webhook" {
    local name source
    for name in schedule:schedule workflow_dispatch:dispatch issues:webhook issue_comment:webhook; do
        run env ISSUE_NUMBER=3 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME="${name%%:*}" ISSUE_EVENT_ACTION=opened \
            ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
        [ "$status" -eq 0 ]
        source="$(jq -r '.result.gate.trigger.source' <<< "${output}")"
        [ "${source}" = "${name##*:}" ]
    done
}

@test "skips when triage:failed label present" {
    run env ISSUE_NUMBER=1 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["needs-triage","triage:failed"]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "reports an issue_comment from a Bot as a Bot actor fact" {
    run env ISSUE_NUMBER=1 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='["triage:needs-info"]' \
        ISSUE_EVENT_NAME=issue_comment ISSUE_EVENT_ACTION=created \
        ISSUE_COMMENT_ID=9 ISSUE_ACTOR=bot ISSUE_ACTOR_TYPE=User \
        ISSUE_COMMENT_USER_TYPE=Bot \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.gate.actor == {login:"bot",type:"Bot",association:"",repository_owner:false} and .result.gate.trigger.source == "webhook"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "hydrates ISSUE_* from GITHUB_EVENT_PATH when ISSUE_NUMBER unset" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "action": "opened",
  "issue": {"number": 9, "title": "T", "body": "B", "labels": [{"name": "bug"}]},
  "sender": {"login": "alice", "type": "User"}
}
EOF
    run env -u ISSUE_NUMBER GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        GITHUB_EVENT_NAME=issues \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.handoff_key == "entity:issue:9" and .result.issue_number == 9' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "hydrates issue facts from gh api on workflow_dispatch with ISSUE_NUMBER only" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "api" ]]; then
    printf '%s\n' '{"title":"From API","body":"body text","labels":[{"name":"bug"}]}'
    exit 0
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export PATH ISSUE_NUMBER=55 GITHUB_EVENT_NAME=workflow_dispatch GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=unit-test-token
    run bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.issue_number == 55 and .result.title == "From API" and .result.body == "body text" and .result.labels == ["bug"]' <<< "${output}"
    [ "$status" -eq 0 ]
}

# schedule_detect: run detect with schedule env; gh api stub returns labels in $1 (JSON array)
function schedule_detect {
    local labels="$1"
    local mock_bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${mock_bin}"
    cat > "${mock_bin}/gh" << EOF2
#!/bin/bash
if [[ "\$1" == "api" ]]; then
    printf '%s\n' '{"title":"Sched title","body":"sched body","labels":$(jq -c '[.[] | {name: .}]' <<< "${labels}")}'
    exit 0
fi
exit 1
EOF2
    chmod +x "${mock_bin}/gh"
    run env PATH="${mock_bin}:${PATH}" ISSUE_NUMBER=7 ISSUE_EVENT_NAME=schedule \
        GITHUB_EVENT_NAME=schedule GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=unit-test-token \
        bash "${DETECT_SCRIPT}"
}

@test "schedule hydrates from gh api and does not skip without triage labels" {
    schedule_detect '["loop:code-review"]'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.title == "Sched title" and .result.labels == ["loop:code-review"]' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "schedule does not skip needs-triage only" {
    schedule_detect '["needs-triage"]'
    [ "$status" -eq 0 ]
    run jq -e '.skip == false' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "schedule skips when any triage label is present" {
    local labels
    for labels in '["loop:code-review","triage:ready"]' '["loop:code-review","triage:needs-info"]' '["triage:failed"]'; do
        schedule_detect "${labels}"
        [ "$status" -eq 0 ]
        run jq -e '.skip == true' <<< "${output}"
        [ "$status" -eq 0 ]
    done
}

@test "workflow_dispatch still does not skip when triage:ready is present" {
    run env ISSUE_NUMBER=8 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='["triage:ready"]' \
        ISSUE_EVENT_NAME=workflow_dispatch ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "omits dispatch flags on labeled(autofix) because autofix workflow handles intake" {
    run env ISSUE_NUMBER=12 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready","autofix"]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=labeled ISSUE_LABEL_NAME=autofix \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e "${NO_DISPATCH_FIELDS}" <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "skips triage:ready labeled with autofix present and emits no dispatch fields" {
    run env ISSUE_NUMBER=12 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready","autofix"]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=labeled ISSUE_LABEL_NAME=triage:ready \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e ".skip == true and ${NO_DISPATCH_FIELDS}" <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "rejects ISSUE_NUMBER zero with structured error" {
    run env ISSUE_NUMBER=0 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='[]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and .skip == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "omits dispatch flags when triage:ready and autofix on issue_comment" {
    run env ISSUE_NUMBER=12 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready","autofix"]' \
        ISSUE_EVENT_NAME=issue_comment ISSUE_EVENT_ACTION=created \
        ISSUE_COMMENT_ID=1 ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e "
        .skip == true
        and ${NO_DISPATCH_FIELDS}
    " <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "omits dispatch flags for Bot actor with triage:ready and autofix" {
    run env ISSUE_NUMBER=12 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready","autofix"]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=labeled ISSUE_LABEL_NAME=autofix \
        ISSUE_ACTOR=dependabot ISSUE_ACTOR_TYPE=Bot \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e "
        .skip == true
        and ${NO_DISPATCH_FIELDS}
    " <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "skips human issue_comment when triage:ready without needs-info" {
    run env ISSUE_NUMBER=1 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready","bug"]' \
        ISSUE_EVENT_NAME=issue_comment ISSUE_EVENT_ACTION=created \
        ISSUE_COMMENT_ID=9 ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "does not skip human issue_comment while triage:needs-info" {
    run env ISSUE_NUMBER=1 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:needs-info"]' \
        ISSUE_EVENT_NAME=issue_comment ISSUE_EVENT_ACTION=created \
        ISSUE_COMMENT_ID=9 ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "omits dispatch flags when triage:ready without autofix" {
    run env ISSUE_NUMBER=12 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready"]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=labeled \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e "${NO_DISPATCH_FIELDS}" <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "omits dispatch flags when triage:failed present with triage:ready and autofix" {
    run env ISSUE_NUMBER=12 ISSUE_TITLE=t ISSUE_BODY=b \
        ISSUE_LABELS_JSON='["triage:ready","autofix","triage:failed"]' \
        ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=labeled \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e "
        .skip == true
        and ${NO_DISPATCH_FIELDS}
    " <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "rejects invalid GITHUB_EVENT_PATH JSON with structured error" {
    printf 'not-json' > "${BATS_TEST_TMPDIR}/bad-event.json"
    run env -u ISSUE_NUMBER GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/bad-event.json" GITHUB_EVENT_NAME=issues bash "${DETECT_SCRIPT}"
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and .skip == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "skill ships no scripts/hooks directory" {
    [ ! -e "$(apm_skill_dir github-issue-triage)/scripts/hooks" ]
}

# association_for runs the detect script on an event payload and prints result.gate.actor.association.
association_for() {
    local event_name="$1" payload="$2"
    printf '%s' "${payload}" > "${BATS_TEST_TMPDIR}/assoc_event.json"
    run env GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/assoc_event.json" GITHUB_EVENT_NAME="${event_name}" bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    jq -r '.result.gate.actor.association' <<< "${output}"
}

# owner_for runs the detect script on an event payload and prints result.gate.actor.repository_owner.
owner_for() {
    local event_name="$1" payload="$2"
    printf '%s' "${payload}" > "${BATS_TEST_TMPDIR}/owner_event.json"
    run env GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/owner_event.json" GITHUB_EVENT_NAME="${event_name}" bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    jq -r '.result.gate.actor.repository_owner' <<< "${output}"
}

@test "hydrates actor.association as the sender's association where the event carries it, never a synthesized value" {
    local issue='"issue":{"number":8,"title":"t","body":"b","state":"open","user":{"login":"author"},"author_association":"MEMBER","labels":[{"name":"needs-triage"}]}'
    local repo='"repository":{"owner":{"login":"the-owner"}}'

    # opened / reopened: the Issue author is the sender
    [ "$(association_for issues "{\"action\":\"opened\",${issue},${repo},\"sender\":{\"login\":\"author\",\"type\":\"User\"}}")" = "MEMBER" ]
    [ "$(association_for issues "{\"action\":\"reopened\",${issue},${repo},\"sender\":{\"login\":\"someone\",\"type\":\"User\"}}")" = "MEMBER" ]
    # other actions: the Issue author's association only when the sender wrote the Issue; the owner gets no synthesized OWNER
    [ -z "$(association_for issues "{\"action\":\"labeled\",${issue},${repo},\"sender\":{\"login\":\"the-owner\",\"type\":\"User\"}}")" ]
    [ "$(association_for issues "{\"action\":\"labeled\",${issue},${repo},\"sender\":{\"login\":\"author\",\"type\":\"User\"}}")" = "MEMBER" ]
    [ -z "$(association_for issues "{\"action\":\"labeled\",${issue},${repo},\"sender\":{\"login\":\"stranger\",\"type\":\"User\"}}")" ]
    [ "$(association_for issues "{\"action\":\"edited\",${issue},${repo},\"sender\":{\"login\":\"author\",\"type\":\"User\"}}")" = "MEMBER" ]
    # comment: the comment author
    [ "$(association_for issue_comment "{\"action\":\"created\",${issue},${repo},\"comment\":{\"id\":9,\"author_association\":\"COLLABORATOR\",\"user\":{\"type\":\"User\"}},\"sender\":{\"login\":\"c\",\"type\":\"User\"}}")" = "COLLABORATOR" ]
    [ "$(association_for issue_comment "{\"action\":\"created\",${issue},${repo},\"comment\":{\"id\":9,\"author_association\":\"NONE\",\"user\":{\"type\":\"User\"}},\"sender\":{\"login\":\"c\",\"type\":\"User\"}}")" = "NONE" ]
}

@test "hydrates actor.repository_owner as whether the sender owns the repository" {
    local issue='"issue":{"number":8,"title":"t","body":"b","state":"open","user":{"login":"author"},"author_association":"MEMBER","labels":[{"name":"needs-triage"}]}'
    local repo='"repository":{"owner":{"login":"the-owner"}}'

    [ "$(owner_for issues "{\"action\":\"labeled\",${issue},${repo},\"sender\":{\"login\":\"the-owner\",\"type\":\"User\"}}")" = "true" ]
    [ "$(owner_for issues "{\"action\":\"labeled\",${issue},${repo},\"sender\":{\"login\":\"stranger\",\"type\":\"User\"}}")" = "false" ]
    [ "$(owner_for issues "{\"action\":\"labeled\",${issue},\"sender\":{\"login\":\"the-owner\",\"type\":\"User\"}}")" = "false" ]
    [ "$(owner_for issues "{\"action\":\"labeled\",${issue},${repo}}")" = "false" ]
}

@test "an ISSUE_ACTOR_ASSOCIATION seed wins over the event" {
    run env ISSUE_NUMBER=5 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME=issues ISSUE_EVENT_ACTION=opened \
        ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User ISSUE_ACTOR_ASSOCIATION=OWNER bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.result.gate.actor.association == "OWNER"' <<< "${output}"
    [ "$status" -eq 0 ]
}

# gate_reason runs the detect script on an event and prints the admission gate verdict (admit or the skip reason).
gate_reason() {
    local event_name="$1" payload="$2"
    printf '%s' "${payload}" > "${BATS_TEST_TMPDIR}/gate_event.json"
    run env GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/gate_event.json" GITHUB_EVENT_NAME="${event_name}" bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    # shellcheck disable=SC1091
    source "$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    admission_evaluate "$(jq -c '.result.gate' <<< "${output}")" '{}' | jq -r 'if .admit then "admit" else .skip_reason end'
}

@test "the admission gate applies the trust rule the caller's job if holds to triage events" {
    local trusted='"issue":{"number":8,"title":"t","body":"b","state":"open","user":{"login":"author"},"author_association":"MEMBER","labels":[{"name":"needs-triage"}]}'
    local outsider='"issue":{"number":8,"title":"t","body":"b","state":"open","user":{"login":"author"},"author_association":"NONE","labels":[{"name":"needs-triage"}]}'
    local repo='"repository":{"owner":{"login":"the-owner"}}'
    local human='"sender":{"login":"author","type":"User"}'

    [ "$(gate_reason issues "{\"action\":\"opened\",${trusted},${repo},${human}}")" = "admit" ]
    [ "$(gate_reason issues "{\"action\":\"opened\",${outsider},${repo},${human}}")" = "actor_untrusted" ]
    [ "$(gate_reason issues "{\"action\":\"reopened\",${trusted},${repo},\"sender\":{\"login\":\"someone\",\"type\":\"User\"}}")" = "admit" ]
    [ "$(gate_reason issues "{\"action\":\"labeled\",${outsider},${repo},\"sender\":{\"login\":\"the-owner\",\"type\":\"User\"}}")" = "admit" ]
    [ "$(gate_reason issues "{\"action\":\"labeled\",${trusted},${repo},\"sender\":{\"login\":\"stranger\",\"type\":\"User\"}}")" = "actor_untrusted" ]
    [ "$(gate_reason issues "{\"action\":\"opened\",${trusted},${repo},\"sender\":{\"login\":\"dependabot[bot]\",\"type\":\"Bot\"}}")" = "actor_untrusted" ]
    [ "$(gate_reason issue_comment "{\"action\":\"created\",${trusted},${repo},\"comment\":{\"id\":9,\"author_association\":\"COLLABORATOR\",\"user\":{\"type\":\"User\"}},${human}}")" = "admit" ]
    [ "$(gate_reason issue_comment "{\"action\":\"created\",${trusted},${repo},\"comment\":{\"id\":9,\"author_association\":\"NONE\",\"user\":{\"type\":\"User\"}},${human}}")" = "actor_untrusted" ]
    [ "$(gate_reason issue_comment "{\"action\":\"created\",${trusted},${repo},\"comment\":{\"id\":9,\"author_association\":\"MEMBER\",\"user\":{\"type\":\"Bot\"}},${human}}")" = "actor_untrusted" ]
}

@test "the admission gate admits dispatch and schedule triage runs without actor facts" {
    run env ISSUE_NUMBER=3 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME=workflow_dispatch ISSUE_ACTOR=alice ISSUE_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    # shellcheck disable=SC1091
    source "$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    [ "$(admission_evaluate "$(jq -c '.result.gate' <<< "${output}")" '{}' | jq -r '.admit')" = "true" ]
    run env ISSUE_NUMBER=3 ISSUE_TITLE=t ISSUE_BODY=b ISSUE_LABELS_JSON='[]' ISSUE_EVENT_NAME=schedule bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    [ "$(admission_evaluate "$(jq -c '.result.gate' <<< "${output}")" '{}' | jq -r '.admit')" = "true" ]
}
