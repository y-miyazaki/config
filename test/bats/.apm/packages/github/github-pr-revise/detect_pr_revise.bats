#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/github/.apm/skills/github-pr-revise/scripts/detect_pr_revise.sh
#
# Use cases:
# - Gathered comments need a trusted author_association; a missing one is dropped (fail closed)
# - Skip an empty body; report bots, mention and association as result.gate facts for the admission gate
# - The admission gate refuses bot actors, a missing or wrong mention, and an untrusted association (webhook and dispatch)
# - Proceed for mention-gated comment and trusted dispatch feedback
# - Hydrate inline review path/line/side/diff_hunk/comment_id into result
# - Keep path/line empty for issue_comment (compat)
# - Emit result.comments array (trigger fallback and PR_COMMENTS_JSON gather)
# - Skip when gathered comments array is empty
# - Emit the error JSON on stdout when listing PR comments fails
# - Add parent_body for replies (trigger and API-gathered); omit when absent or unavailable
# - A submitted review with the mention yields its summary body plus every inline comment of that review
# - Gather via mocked gh filters eyes/bot/mention and batches review+issue comments

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DETECT_SCRIPT="$(apm_skill_script_path github-pr-revise detect_pr_revise.sh)"

# The runner's event payload (a pull_request event with the PR author as sender) would hydrate
# PR_ACTOR* in tests that do not set them; tests that need an event pass GITHUB_EVENT_PATH themselves.
setup() {
    unset GITHUB_EVENT_PATH
}

# gate_verdict: Evaluate the result.gate of the last detect output with the admission gate and print the skip reason.
# loop-detect decided the PR scope (head origin included) while listing PRs, so it passes the PR target as already scoped.
gate_verdict() {
    # shellcheck disable=SC1091
    source "$(bats_workspace_root)/.github/actions/loop-detect/lib/internal/_init.sh"
    admission_evaluate "$(jq -c '.result.gate // null' <<< "${DETECT_OUT}")" '{}' "" "true" | jq -r 'if .admit then "admit" else .skip_reason end'
}

@test "detect_pr_revise keeps path and line empty for issue_comment events" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "action": "created",
  "issue": {
    "number": 42,
    "pull_request": {
      "url": "https://api.github.com/repos/o/r/pulls/42"
    }
  },
  "comment": {
    "id": 9001,
    "body": "@loop please rename the helper",
    "user": {
      "login": "maintainer",
      "type": "User"
    },
    "author_association": "MEMBER"
  }
}
EOF
    run env GITHUB_EVENT_NAME=issue_comment \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and .result.pr_number == "42"
        and .result.comment_id == 9001
        and .result.path == ""
        and .result.line == ""
        and .result.side == ""
        and .result.diff_hunk == ""
        and (.result.comment_body | test("@loop"))
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise proceeds with inline fields from pull_request_review_comment" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "action": "created",
  "pull_request": {
    "number": 77
  },
  "comment": {
    "id": 555001,
    "body": "@loop fix the null check here",
    "path": "pkg/foo/bar.go",
    "line": 42,
    "original_line": 40,
    "side": "RIGHT",
    "diff_hunk": "@@ -40,3 +40,5 @@\n func Example() {\n-        return nil\n+        if x == nil {\n+                return err\n+        }",
    "user": {
      "login": "maintainer",
      "type": "User"
    },
    "author_association": "MEMBER"
  }
}
EOF
    run env GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and .result.pr_number == "77"
        and .result.comment_id == 555001
        and .result.path == "pkg/foo/bar.go"
        and .result.line == 42
        and .result.side == "RIGHT"
        and (.result.diff_hunk | test("func Example"))
        and (.result.comment_body | test("@loop"))
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise reports a bot actor as a gate fact and the gate refuses it" {
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='@loop please fix' \
        PR_ACTOR_TYPE=Bot PR_ACTOR_ASSOCIATION=MEMBER GITHUB_EVENT_NAME=issue_comment bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    DETECT_OUT="${output}"
    run jq -e '.skip == false and .result.gate.actor.type == "Bot"' <<< "${output}"
    [ "$status" -eq 0 ]
    [ "$(gate_verdict)" = "actor_untrusted" ]
}

@test "detect_pr_revise reports a missing mention as a gate fact and the gate refuses it" {
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='looks good' \
        PR_ACTOR_TYPE=User PR_ACTOR_ASSOCIATION=MEMBER GITHUB_EVENT_NAME=issue_comment bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    DETECT_OUT="${output}"
    run jq -e '.skip == false and .result.gate.trigger.mention_required == true and .result.gate.trigger.mention_present == false' <<< "${output}"
    [ "$status" -eq 0 ]
    [ "$(gate_verdict)" = "mention_missing" ]
}

@test "detect_pr_revise skips human with empty comment body" {
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='' \
        PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == true and .status == "ok"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise proceeds for human with @loop" {
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='@loop please fix tests' \
        PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and .result.pr_number == "5"
        and (.result.comments | length) == 1
        and (.result.comments[0].body | test("@loop"))
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise respects custom PR_MENTION" {
    run env PR_NUMBER=5 PR_MENTION='@waza' PR_COMMENT_BODY='@loop ignore' \
        PR_ACTOR_TYPE=User PR_ACTOR_ASSOCIATION=MEMBER GITHUB_EVENT_NAME=issue_comment bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    DETECT_OUT="${output}"
    [ "$(gate_verdict)" = "mention_missing" ]

    run env PR_NUMBER=5 PR_MENTION='@waza' PR_COMMENT_BODY='@waza please revise' \
        PR_ACTOR_TYPE=User PR_ACTOR_ASSOCIATION=MEMBER GITHUB_EVENT_NAME=issue_comment bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    DETECT_OUT="${output}"
    run jq -e '.skip == false' <<< "${output}"
    [ "$status" -eq 0 ]
    [ "$(gate_verdict)" = "admit" ]
}

@test "detect_pr_revise rejects invalid PR_NUMBER with structured error" {
    run env PR_NUMBER=0 PR_MENTION='@loop' PR_COMMENT_BODY='@loop please fix' \
        PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and .skip == true' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise skips @loopback substring false positive" {
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='@loopback please fix' PR_ACTOR_TYPE=User \
        PR_ACTOR_ASSOCIATION=MEMBER GITHUB_EVENT_NAME=issue_comment bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    DETECT_OUT="${output}"
    [ "$(gate_verdict)" = "mention_missing" ]
}

@test "detect_pr_revise proceeds for workflow_dispatch without mention" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "inputs": {
    "pr_number": "9",
    "feedback": "Please fix the failing test"
  }
}
EOF
    run env PR_NUMBER=9 GITHUB_EVENT_NAME=workflow_dispatch \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.comment_body == "Please fix the failing test"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise skips workflow_dispatch without feedback" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "inputs": {
    "pr_number": "9",
    "feedback": ""
  }
}
EOF
    run env PR_NUMBER=9 GITHUB_EVENT_NAME=workflow_dispatch \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == true and (.message | test("feedback"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise proceeds for repository_dispatch with client_payload feedback" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "client_payload": {
    "pr_number": "12",
    "feedback": "Revise error handling"
  },
  "sender": {
    "login": "maintainer",
    "type": "User",
    "author_association": "MEMBER"
  }
}
EOF
    run env PR_NUMBER=12 GITHUB_EVENT_NAME=repository_dispatch \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.comment_body == "Revise error handling"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise reports an external contributor on repository_dispatch for the gate" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "client_payload": {
    "pr_number": "12",
    "feedback": "Revise error handling"
  },
  "sender": {
    "login": "contributor",
    "type": "User",
    "author_association": "CONTRIBUTOR"
  }
}
EOF
    run env PR_NUMBER=12 GITHUB_EVENT_NAME=repository_dispatch \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    DETECT_OUT="${output}"
    run jq -e '.skip == false and .result.gate.actor.association == "CONTRIBUTOR" and .result.gate.trigger.source == "dispatch"' <<< "${output}"
    [ "$status" -eq 0 ]
    [ "$(gate_verdict)" = "actor_untrusted" ]
}
@test "detect_pr_revise emits comment_id and event_name from event" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "comment": {
    "id": 4242,
    "body": "@loop please fix",
    "user": {"login": "maintainer", "type": "User"},
    "author_association": "MEMBER"
  },
  "issue": {
    "number": 5,
    "pull_request": {}
  }
}
EOF
    run env GITHUB_EVENT_NAME=issue_comment GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.comment_id == 4242 and .result.event_name == "issue_comment"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise emits comment_id for review comment event" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "comment": {
    "id": 9090,
    "body": "@loop apply this",
    "user": {"login": "maintainer", "type": "User"},
    "author_association": "OWNER"
  },
  "pull_request": {
    "number": 8
  }
}
EOF
    run env GITHUB_EVENT_NAME=pull_request_review_comment GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" PR_ACTOR_TYPE=User bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and .result.comment_id == 9090 and .result.event_name == "pull_request_review_comment" and .result.pr_number == "8"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise gives the checker the whole body of a long comment" {
    comments="$(jq -nc '[{comment_id: 1, body: ("@loop " + ("a" * 400) + "\nsecond request"), source: "issue_comment"}]')"
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='@loop one' \
        PR_ACTOR_TYPE=User PR_COMMENTS_JSON="${comments}" bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.verifier_context | test("second request")' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise emits comments from PR_COMMENTS_JSON override" {
    comments='[{"comment_id":1,"body":"@loop one","path":"a.go","line":10,"side":"RIGHT","diff_hunk":"@@","in_reply_to_id":null,"source":"pull_request_review_comment","actor":"maintainer"},{"comment_id":2,"body":"@loop two","path":"","line":null,"side":"","diff_hunk":"","in_reply_to_id":null,"source":"issue_comment","actor":"maintainer"}]'
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='@loop one' \
        PR_ACTOR_TYPE=User PR_COMMENTS_JSON="${comments}" bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and (.result.comments | length) == 2
        and .result.comments[0].comment_id == 1
        and .result.comments[1].comment_id == 2
        and (.verifier_context | test("PR Revise Comments"))
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise skips when gathered comments array is empty" {
    run env PR_NUMBER=5 PR_MENTION='@loop' PR_COMMENT_BODY='@loop please fix' \
        PR_ACTOR_TYPE=User PR_COMMENTS_JSON='[]' bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == true
        and .status == "ok"
        and (.message | test("no open"))
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise drops gathered comments with a missing or untrusted author_association" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "api" && "$*" == *"issues/77/comments"* ]]; then
    printf '%s\n' '[{"id":101,"body":"@loop no assoc","user":{"login":"maintainer","type":"User"},"reactions":{"eyes":0}},{"id":102,"body":"@loop outsider","user":{"login":"stranger","type":"User"},"author_association":"NONE","reactions":{"eyes":0}},{"id":103,"body":"@loop trusted","user":{"login":"maintainer","type":"User"},"author_association":"MEMBER","reactions":{"eyes":0}}]'
    exit 0
fi
if [[ "$1" == "api" && "$*" == *"pulls/77/comments"* ]]; then
    printf '%s\n' '[{"id":201,"body":"@loop no assoc","path":"a.go","line":1,"side":"RIGHT","user":{"login":"maintainer","type":"User"},"reactions":{"eyes":0}}]'
    exit 0
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export PATH
    run env PR_NUMBER=77 PR_MENTION='@loop' PR_COMMENT_BODY='@loop trusted' \
        PR_ACTOR_TYPE=User GITHUB_EVENT_NAME=issue_comment \
        GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=token \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and ([.result.comments[].comment_id] | sort) == [103]' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise counts only the loop's own eyes reaction as a claim" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "api" && "$2" == "user" ]]; then
    printf '%s\n' 'loopuser'
    exit 0
fi
if [[ "$*" == *"issues/comments/101/reactions"* ]]; then
    printf '%s\n' '[{"id":7,"content":"eyes","user":{"login":"loop[bot]","type":"Bot"}}]'
    exit 0
fi
if [[ "$*" == *"issues/comments/102/reactions"* ]]; then
    printf '%s\n' '[{"id":8,"content":"eyes","user":{"login":"stranger","type":"User"}},{"id":9,"content":"+1","user":{"login":"loop[bot]","type":"Bot"}}]'
    exit 0
fi
if [[ "$*" == *"issues/comments/103/reactions"* ]]; then
    exit 1
fi
if [[ "$*" == *"issues/comments/104/reactions"* ]]; then
    printf '%s\n' '[{"id":10,"content":"eyes","user":{"login":"loopuser","type":"User"}}]'
    exit 0
fi
if [[ "$1" == "api" && "$*" == *"issues/77/comments"* ]]; then
    printf '%s\n' '[{"id":101,"body":"@loop bot-claimed","user":{"login":"m","type":"User"},"author_association":"MEMBER","reactions":{"eyes":1}},{"id":102,"body":"@loop human-eyes","user":{"login":"m","type":"User"},"author_association":"MEMBER","reactions":{"eyes":1}},{"id":103,"body":"@loop api-error","user":{"login":"m","type":"User"},"author_association":"MEMBER","reactions":{"eyes":2}},{"id":104,"body":"@loop pat-claimed","user":{"login":"m","type":"User"},"author_association":"MEMBER","reactions":{"eyes":1}}]'
    exit 0
fi
if [[ "$1" == "api" && "$*" == *"pulls/77/comments"* ]]; then
    printf '%s\n' '[]'
    exit 0
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export PATH
    run env PR_NUMBER=77 PR_MENTION='@loop' PR_COMMENT_BODY='@loop human-eyes' \
        PR_ACTOR_TYPE=User GITHUB_EVENT_NAME=issue_comment \
        GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=token \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and ([.result.comments[].comment_id] | sort) == [102]' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise emits the error JSON when listing PR comments fails" {
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    printf '#!/bin/bash\nexit 1\n' > "${BATS_TEST_TMPDIR}/bin/gh"
    chmod +x "${BATS_TEST_TMPDIR}/bin/gh"
    run env PATH="${BATS_TEST_TMPDIR}/bin:${PATH}" PR_NUMBER=77 PR_MENTION='@loop' PR_COMMENT_BODY='@loop inline' \
        PR_ACTOR_TYPE=User GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=token \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 1 ]
    jq -e '.status == "error" and (.message | contains("failed to list issue comments"))' <<< "${output}"
}

@test "detect_pr_revise gathers open comments via mocked gh api" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "api" && "$*" == *"issues/77/comments"* ]]; then
    printf '%s\n' '[{"id":101,"body":"@loop convo","user":{"login":"maintainer","type":"User"},"author_association":"MEMBER","reactions":{"eyes":0}}]'
    exit 0
fi
if [[ "$1" == "api" && "$*" == *"pulls/77/comments"* ]]; then
    printf '%s\n' '[{"id":202,"body":"@loop inline","path":"pkg/foo.go","line":9,"start_line":7,"subject_type":"line","side":"RIGHT","diff_hunk":"@@ -1 +1 @@","in_reply_to_id":null,"user":{"login":"maintainer","type":"User"},"author_association":"OWNER","reactions":{"eyes":0}},{"id":203,"body":"@loop claimed","path":"pkg/bar.go","line":3,"side":"RIGHT","user":{"login":"maintainer","type":"User"},"author_association":"OWNER","reactions":{"eyes":1}},{"id":204,"body":"no mention","path":"pkg/baz.go","line":1,"side":"RIGHT","user":{"login":"maintainer","type":"User"},"author_association":"OWNER","reactions":{"eyes":0}}]'
    exit 0
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export PATH
    run env PR_NUMBER=77 PR_MENTION='@loop' PR_COMMENT_BODY='@loop inline' \
        PR_ACTOR_TYPE=User GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=token \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and ([.result.comments[].comment_id] | sort) == [101,202]
        and (.result.comments | map(select(.comment_id == 202)) | .[0].path) == "pkg/foo.go"
        and (.result.comments | map(select(.comment_id == 202)) | .[0].start_line) == 7
        and (.result.comments | map(select(.comment_id == 202)) | .[0].subject_type) == "line"
        and (.result.comments | map(select(.comment_id == 101)) | .[0].source) == "issue_comment"
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise hydrates in_reply_to_id from review comment event" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "action": "created",
  "pull_request": { "number": 11 },
  "comment": {
    "id": 700,
    "body": "@loop follow up",
    "path": "x.go",
    "line": 5,
    "side": "RIGHT",
    "diff_hunk": "@@",
    "in_reply_to_id": 699,
    "user": { "login": "maintainer", "type": "User" },
    "author_association": "MEMBER"
  }
}
EOF
    run env GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and .result.in_reply_to_id == 699
        and .result.comments[0].in_reply_to_id == 699
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise hydrates start_line and subject_type from review comment event" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "action": "created",
  "pull_request": { "number": 11 },
  "comment": {
    "id": 800,
    "body": "@loop fix this range",
    "path": "x.go",
    "line": 12,
    "start_line": 8,
    "side": "RIGHT",
    "subject_type": "line",
    "diff_hunk": "@@",
    "user": { "login": "maintainer", "type": "User" },
    "author_association": "MEMBER"
  }
}
EOF
    run env GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and .result.start_line == 8
        and .result.subject_type == "line"
        and .result.comments[0].start_line == 8
        and .result.comments[0].subject_type == "line"
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise hydrates file-level subject_type without line" {
    cat > "${BATS_TEST_TMPDIR}/event.json" << 'EOF'
{
  "action": "created",
  "pull_request": { "number": 11 },
  "comment": {
    "id": 801,
    "body": "@loop rename this file",
    "path": "x.go",
    "subject_type": "file",
    "user": { "login": "maintainer", "type": "User" },
    "author_association": "MEMBER"
  }
}
EOF
    run env GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and .result.subject_type == "file"
        and .result.path == "x.go"
        and .result.comments[0].subject_type == "file"
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise adds parent_body for a reply to a review comment" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "api" && "$*" == *"pulls/comments/699"* ]]; then
    printf '%s\n' '**#1 [Critical]** nil deref in handler'
    exit 0
fi
printf 'unexpected gh: %s\n' "$*" >&2
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export PATH
    run env PR_NUMBER=11 PR_MENTION='@loop' PR_COMMENT_BODY='@loop please fix' \
        PR_COMMENT_IN_REPLY_TO_ID=699 PR_ACTOR_TYPE=User \
        GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_REPOSITORY=owner/repo GH_TOKEN= GITHUB_TOKEN= \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '
        .skip == false
        and (.result.comments[0].parent_body | startswith("**#1 [Critical]**"))
    ' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise adds parent_body to API-gathered reply comments" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "api" && "$*" == *"issues/77/comments"* ]]; then
    printf '%s\n' '[]'
    exit 0
fi
if [[ "$1" == "api" && "$*" == *"pulls/77/comments"* ]]; then
    printf '%s\n' '[{"id":202,"body":"@loop fix","path":"a.go","line":9,"side":"RIGHT","in_reply_to_id":150,"user":{"login":"maintainer","type":"User"},"author_association":"OWNER","reactions":{"eyes":0}}]'
    exit 0
fi
if [[ "$1" == "api" && "$*" == *"pulls/comments/150"* ]]; then
    printf '%s\n' '**#2 [Warning]** missing test'
    exit 0
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export PATH
    run env PR_NUMBER=77 PR_MENTION='@loop' PR_COMMENT_BODY='@loop fix' \
        PR_ACTOR_TYPE=User GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=token \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.result.comments[0].parent_body == "**#2 [Warning]** missing test"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise omits parent_body when there is no in_reply_to_id" {
    run env PR_NUMBER=11 PR_MENTION='@loop' PR_COMMENT_BODY='@loop please fix' \
        PR_ACTOR_TYPE=User GITHUB_EVENT_NAME=pull_request_review_comment \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.result.comments[0] | has("parent_body") | not' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_pr_revise omits parent_body and still succeeds when the parent fetch fails" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    printf '#!/bin/bash\nexit 1\n' > "${MOCK_BIN}/gh"
    chmod +x "${MOCK_BIN}/gh"
    PATH="${MOCK_BIN}:${PATH}"
    export PATH
    run env PR_NUMBER=11 PR_MENTION='@loop' PR_COMMENT_BODY='@loop please fix' \
        PR_COMMENT_IN_REPLY_TO_ID=699 PR_ACTOR_TYPE=User \
        GITHUB_EVENT_NAME=pull_request_review_comment \
        GITHUB_REPOSITORY=owner/repo GH_TOKEN= GITHUB_TOKEN= \
        bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    run jq -e '.skip == false and (.result.comments[0] | has("parent_body") | not)' <<< "${output}"
    [ "$status" -eq 0 ]
}

# review_event: Write a pull_request_review event with the given body, association and user type
review_event() {
    jq -n --arg body "$1" --arg assoc "$2" --arg type "$3" '{action: "submitted", pull_request: {number: 77},
        review: {id: 900, body: $body, state: "commented", user: {login: "maintainer", type: $type}, author_association: $assoc},
        sender: {login: "maintainer", type: $type}}' > "${BATS_TEST_TMPDIR}/event.json"
}

@test "detect_pr_revise takes a review summary and all inline comments of that review" {
    MOCK_BIN="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${MOCK_BIN}"
    cat > "${MOCK_BIN}/gh" << 'EOF'
#!/bin/bash
if [[ "$1" == "api" && "$*" == *"issues/77/comments"* ]]; then
    printf '%s\n' '[]'
    exit 0
fi
if [[ "$1" == "api" && "$*" == *"pulls/77/comments"* ]]; then
    printf '%s\n' '[{"id":201,"pull_request_review_id":900,"body":"rename this","path":"a.go","line":1,"user":{"login":"maintainer","type":"User"},"author_association":"OWNER"},{"id":202,"pull_request_review_id":901,"body":"other review","path":"a.go","line":2,"user":{"login":"maintainer","type":"User"},"author_association":"OWNER"},{"id":203,"pull_request_review_id":900,"body":"bot text","path":"a.go","line":3,"user":{"login":"b","type":"Bot"},"author_association":"OWNER"},{"id":204,"pull_request_review_id":900,"body":"stranger","path":"a.go","line":4,"user":{"login":"s","type":"User"},"author_association":"NONE"}]'
    exit 0
fi
exit 1
EOF
    chmod +x "${MOCK_BIN}/gh"
    review_event "@loop apply these" OWNER User
    run env PATH="${MOCK_BIN}:${PATH}" GITHUB_EVENT_NAME=pull_request_review GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" \
        GITHUB_REPOSITORY=owner/repo GITHUB_TOKEN=token bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    DETECT_OUT="${output}"
    run jq -c '[.result.pr_number, .result.comment_id, (.result.comments | map([.source, .comment_id, .body]))]' <<< "${DETECT_OUT}"
    [ "${output}" = '["77","",[["pull_request_review","","@loop apply these"],["pull_request_review_comment",201,"rename this"]]]' ]
    [ "$(gate_verdict)" = "admit" ]
}

@test "detect_pr_revise takes a review summary without API access from the event alone" {
    review_event "@loop apply" MEMBER User
    run env GITHUB_REPOSITORY= GITHUB_EVENT_NAME=pull_request_review GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" bash "${DETECT_SCRIPT}"
    [ "$status" -eq 0 ]
    [ "$(jq -c '.result.comments | map(.source)' <<< "${output}")" = '["pull_request_review"]' ]
}

@test "detect_pr_revise reports an untrusted, Bot or mention-less review for the gate" {
    local spec body assoc type
    for spec in "@loop fix|NONE|User" "@loop fix|OWNER|Bot" "looks good|OWNER|User"; do
        IFS='|' read -r body assoc type <<< "${spec}"
        review_event "${body}" "${assoc}" "${type}"
        DETECT_OUT="$(GITHUB_REPOSITORY='' GITHUB_EVENT_NAME=pull_request_review GITHUB_EVENT_PATH="${BATS_TEST_TMPDIR}/event.json" bash "${DETECT_SCRIPT}")"
        [ "$(gate_verdict)" != "admit" ]
    done
}
