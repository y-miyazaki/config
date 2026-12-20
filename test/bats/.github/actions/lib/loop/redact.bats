#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .github/actions/lib/loop/redact.sh
#
# Use cases:
# - redact_sensitive_text redacts Bearer tokens
# - redact_sensitive_text redacts a multi-word Authorization scheme value
# - redact_sensitive_text redacts PEM blocks and JWTs
# - redact_sensitive_text redacts a multi-line PEM block and fine-grained GitHub tokens
# - redact_sensitive_text redacts an encrypted PEM block whose header lines contain hyphens
# - redact_sensitive_text redacts GitHub and AWS access key patterns
# - redact_sensitive_text redacts key=value secrets regardless of separator
# - redact_sensitive_text redacts sk- API keys (Anthropic, OpenAI project, generic)
# - redact_sensitive_text redacts JSON "key": "value" secrets (quote before the colon)
# - redact_sensitive_text redacts credentials embedded in a URL
# - redact_sensitive_text redacts Slack tokens
# - redact_sensitive_text leaves a benign string unchanged

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    bats_source_rel ".github/actions/lib/loop/redact.sh"
}

@test "redact_sensitive_text redacts Bearer tokens" {
    run redact_sensitive_text 'Authorization: Bearer abc.def-123_token'
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"abc.def-123_token"* ]]
}

@test "redact_sensitive_text redacts a multi-word Authorization scheme value" {
    # Dummy base64 credential shape only — not a real secret.
    run redact_sensitive_text 'Authorization: Basic dXNlcjpwYXNzd29yZA==' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output == *"Authorization: [REDACTED]"* ]]
    [[ $output != *"dXNlcjpwYXNzd29yZA=="* ]] # pragma: allowlist secret betterleaks:allow
}

@test "redact_sensitive_text redacts PEM blocks and JWTs" {
    # Marker is split so the detect-private-key pre-commit hook does not
    # flag this fixture as a real key.
    local kind="PRIVATE"" KEY"
    run redact_sensitive_text "-----BEGIN ${kind}-----abc123-----END ${kind}-----"
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED-PEM]"* ]]
    [[ $output != *"abc123"* ]]

    run redact_sensitive_text 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk' # betterleaks:allow # pragma: allowlist secret
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED-JWT]"* ]]
    [[ $output != *"eyJhbGciOiJIUzI1NiJ9"* ]]
}

@test "redact_sensitive_text redacts a multi-line PEM block and fine-grained GitHub tokens" {
    local kind="PRIVATE"" KEY"
    local pem
    pem="$(printf 'before\n-----BEGIN %s-----\nMIIEvQIBADANBgkq\nabc123def456\n-----END %s-----\nafter' "${kind}" "${kind}")"
    run redact_sensitive_text "${pem}"
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED-PEM]"* ]]
    [[ $output != *"MIIEvQIBADANBgkq"* ]]
    [[ $output != *"abc123def456"* ]] # pragma: allowlist secret
    [[ $output == *"before"* && $output == *"after"* ]]

    run redact_sensitive_text 'github_pat_11ABCDEFG0abcdefghijklmnopqrstuvwxyz0123456789' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"github_pat_11ABCDEFG0"* ]] # pragma: allowlist secret betterleaks:allow
}

@test "redact_sensitive_text redacts an encrypted PEM block whose header lines contain hyphens" {
    local kind="RSA PRIVATE"" KEY"
    local pem
    pem="$(printf 'before\n-----BEGIN %s-----\nProc-Type: 4,ENCRYPTED\nDEK-Info: AES-128-CBC,ABCDEF\n\nMIIEvQIBADANBgkq\n-----END %s-----\nafter' "${kind}" "${kind}")"
    run redact_sensitive_text "${pem}"
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED-PEM]"* ]]
    [[ $output != *"MIIEvQIBADANBgkq"* ]]
    [[ $output != *"DEK-Info"* ]]
    [[ $output == *"before"* && $output == *"after"* ]]
}

@test "redact_sensitive_text redacts GitHub and AWS access key patterns" {
    # Dummy token shapes only — not real credentials.
    run redact_sensitive_text 'token ghp_FAKE_TOKEN_FOR_UNIT_TEST_ONLY_0000' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"ghp_FAKE_TOKEN_FOR_UNIT_TEST_ONLY_0000"* ]] # pragma: allowlist secret betterleaks:allow

    run redact_sensitive_text 'AKIAABCDEFGHIJKLMNOP' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"AKIAABCDEFGHIJKLMNOP"* ]] # pragma: allowlist secret betterleaks:allow

    # Temporary STS keys start with ASIA; the secret access key follows its variable name
    run redact_sensitive_text 'ASIAABCDEFGHIJKLMNOP'                                             # pragma: allowlist secret betterleaks:allow
    [[ $output != *"ASIAABCDEFGHIJKLMNOP"* ]]                                                    # pragma: allowlist secret betterleaks:allow
    run redact_sensitive_text 'aws_secret_access_key = FAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKE' # pragma: allowlist secret betterleaks:allow
    [[ $output != *"FAKEFAKEFAKE"* ]]
    run redact_sensitive_text 'AWS_SECRET_ACCESS_KEY=FAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKE' # pragma: allowlist secret betterleaks:allow
    [[ $output != *"FAKEFAKEFAKE"* ]]
}

@test "redact_sensitive_text redacts key=value secrets regardless of separator" {
    run redact_sensitive_text 'password=hunter2secretvalue' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output == *"password=[REDACTED]"* ]]
    [[ $output != *"hunter2secretvalue"* ]] # pragma: allowlist secret betterleaks:allow

    run redact_sensitive_text 'api_key: abcDEF1234567890' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output == *"[REDACTED]"* ]]
    [[ $output != *"abcDEF1234567890"* ]] # pragma: allowlist secret betterleaks:allow
}

@test "redact_sensitive_text redacts credentials embedded in a URL" {
    run redact_sensitive_text 'cloning https://deploy:s3cr3tpass@example.com/org/repo.git failed' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [ "$output" = "cloning https://[REDACTED]@example.com/org/repo.git failed" ]
}

@test "redact_sensitive_text redacts JSON key value secrets" {
    run redact_sensitive_text '{"api_key": "abcDEF1234567890", "password":"hunter2secret", "name": "x"}' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output != *"abcDEF1234567890"* ]] # pragma: allowlist secret betterleaks:allow
    [[ $output != *"hunter2secret"* ]]    # pragma: allowlist secret betterleaks:allow
    [[ $output == *'"name": "x"'* ]]
}

@test "redact_sensitive_text redacts Slack tokens" {
    run redact_sensitive_text 'token xoxb-1234567890-abcdefghij here' # pragma: allowlist secret betterleaks:allow
    [ "$status" -eq 0 ]
    [[ $output != *"xoxb-1234567890"* ]] # pragma: allowlist secret betterleaks:allow
}

@test "redact_sensitive_text redacts sk- API keys" {
    local key
    for key in sk-ant-api03-AbCdEf0123456789_xyz-AbCdEf sk-proj-AbCdEf0123456789xyzAbCdEf sk-AbCdEf0123456789xyzAbCdEf; do # pragma: allowlist secret betterleaks:allow
        run redact_sensitive_text "key ${key} end"
        [ "$status" -eq 0 ]
        [ "$output" = "key [REDACTED] end" ]
    done
}

@test "redact_sensitive_text leaves a benign string unchanged" {
    local text='risk-assessment-for-the-quarterly-report task-list-of-things failed at step 3: see https://example.com/a?b=c'
    run redact_sensitive_text "${text}"
    [ "$status" -eq 0 ]
    [ "$output" = "${text}" ]
}
