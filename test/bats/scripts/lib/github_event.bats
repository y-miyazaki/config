#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for scripts/lib/github_event.sh
#
# Use cases:
# - the sender's association is reported only where the event carries it (comment author, Issue author on opened/reopened or when the sender wrote the Issue)
# - the repository owner is reported as a fact and never as an association
# - an event without a sender or an Issue gives empty facts, never an error
# - workflow_dispatch and repository_dispatch are dispatch, schedule is schedule, every other or unknown event is webhook

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel "scripts/lib/github_event.sh"
    ISSUE='"issue":{"number":8,"user":{"login":"author"},"author_association":"MEMBER"},"repository":{"owner":{"login":"the-owner"}}'
}

# actor_field prints one field of the actor facts of an event payload.
actor_field() {
    github_event_actor_json "$1" | jq -r ".$2"
}

@test "github_event_actor_json gives empty facts for a payload without sender" {
    run github_event_actor_json '{}'
    [ "$status" -eq 0 ]
    [ "$output" = '{"login":"","type":"","association":"","repository_owner":false}' ]
}

@test "github_event_actor_json reports a Bot sender by type" {
    [ "$(actor_field "{\"action\":\"labeled\",${ISSUE},\"sender\":{\"login\":\"app[bot]\",\"type\":\"Bot\"}}" type)" = "Bot" ]
}

@test "github_event_actor_json reports the association only where the event carries the sender's" {
    [ "$(actor_field "{\"action\":\"opened\",${ISSUE},\"sender\":{\"login\":\"author\"}}" association)" = "MEMBER" ]
    [ "$(actor_field "{\"action\":\"labeled\",${ISSUE},\"sender\":{\"login\":\"author\"}}" association)" = "MEMBER" ]
    [ "$(actor_field "{\"action\":\"labeled\",${ISSUE},\"sender\":{\"login\":\"stranger\"}}" association)" = "" ]
    [ "$(actor_field "{\"action\":\"created\",${ISSUE},\"comment\":{\"author_association\":\"NONE\"},\"sender\":{\"login\":\"author\"}}" association)" = "NONE" ]
}

@test "github_event_actor_json reports the repository owner as a fact, not as an association" {
    local payload="{\"action\":\"labeled\",${ISSUE},\"sender\":{\"login\":\"the-owner\",\"type\":\"User\"}}"
    [ "$(actor_field "${payload}" repository_owner)" = "true" ]
    [ "$(actor_field "${payload}" association)" = "" ]
    [ "$(actor_field "{\"action\":\"labeled\",${ISSUE},\"sender\":{\"login\":\"stranger\"}}" repository_owner)" = "false" ]
}

@test "github_event_trigger_source maps event names and treats an unknown one as webhook" {
    [ "$(github_event_trigger_source schedule)" = "schedule" ]
    [ "$(github_event_trigger_source workflow_dispatch)" = "dispatch" ]
    [ "$(github_event_trigger_source repository_dispatch)" = "dispatch" ]
    [ "$(github_event_trigger_source issues)" = "webhook" ]
    [ "$(github_event_trigger_source "")" = "webhook" ]
}
