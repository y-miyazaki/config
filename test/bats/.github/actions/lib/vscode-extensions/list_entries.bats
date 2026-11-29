#!/usr/bin/env bats

# Tests for .github/actions/lib/vscode-extensions/list_entries.js
#
# Use cases:
# - entries come from devcontainer.json extensions and extensions.json recommendations, de-duplicated in first-seen order
# - commented-out entries are ignored and pinned versions are kept
# - // inside strings is kept and trailing commas are tolerated
# - an unreadable file and an entry that is not publisher.name[@version] fail with exit 1
# - an empty file list uses the standard locations that exist, and prints nothing when none exists
# - FILE arguments win over CONFIG_FILES
# - --files prints the resolved file paths
# - a file path that contains "..", starts with "-" or holds other characters is rejected; an absolute path is accepted

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

TARGET_JS="$(bats_workspace_root)/.github/actions/lib/vscode-extensions/list_entries.js"

setup() {
    command -v node > /dev/null 2>&1 || skip "node is required"
    FIXTURE_DIR="${BATS_TEST_TMPDIR}/work"
    mkdir -p "${FIXTURE_DIR}"
}

# list_entries <config_files> [args...]: run the reader inside the fixture directory with CONFIG_FILES set.
list_entries() {
    local config_files="$1"
    shift
    run bash -c 'cd "$1" && CONFIG_FILES="$2" node "$3" "${@:4}"' _ "${FIXTURE_DIR}" "${config_files}" "${TARGET_JS}" "$@"
}

@test "--files prints the resolved paths" {
    list_entries $'  one.json \n\ntwo.json' --files
    [ "${status}" -eq 0 ]
    [ "${output}" = $'one.json\ntwo.json' ]
}

@test "// inside strings is kept and trailing commas are tolerated" {
    cat > "${FIXTURE_DIR}/devcontainer.json" << 'JSON'
{
  "$schema": "https://example.com/schema.json",
  "customizations": { "vscode": { "extensions": ["a.b@1.0.0",], }, },
}
JSON
    list_entries "devcontainer.json"
    [ "${status}" -eq 0 ]
    [ "${output}" = "a.b@1.0.0" ]
}

@test "FILE arguments win over CONFIG_FILES" {
    echo '{ "recommendations": ["a.b@1.0.0"] }' > "${FIXTURE_DIR}/one.json"
    echo '{ "recommendations": ["c.d@2.0.0"] }' > "${FIXTURE_DIR}/two.json"
    list_entries "one.json" two.json
    [ "${status}" -eq 0 ]
    [ "${output}" = "c.d@2.0.0" ]
}

@test "a file path that has .. or starts with - is rejected and an absolute path is accepted" {
    echo '{ "recommendations": ["a.b"] }' > "${FIXTURE_DIR}/abs.json"
    list_entries "${FIXTURE_DIR}/abs.json"
    [ "${status}" -eq 0 ]
    list_entries "../outside.json"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"file path must not start with"* ]]
    list_entries "-x.json"
    [ "${status}" -eq 1 ]
    list_entries 'a b.json'
    [ "${status}" -eq 1 ]
}

@test "an entry that is not publisher.name with an optional version fails" {
    cat > "${FIXTURE_DIR}/devcontainer.json" << 'JSON'
{ "customizations": { "vscode": { "extensions": ["../evil.vsix", "ok.ext@1.0.0"] } } }
JSON
    list_entries "devcontainer.json"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"unsupported extension entry"* ]]
}

@test "an unparsable file fails with its name" {
    printf '{ "recommendations": [' > "${FIXTURE_DIR}/extensions.json"
    list_entries "extensions.json"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"cannot read extensions.json"* ]]
}

@test "commented-out entries are ignored and pinned versions are kept" {
    cat > "${FIXTURE_DIR}/devcontainer.json" << 'JSON'
{
  "customizations": {
    "vscode": {
      "extensions": [
        "esbenp.prettier-vscode@12.4.0",
        // "github.copilot@1.388.0",
        /* "ms-python.python@2026.10.0", */
        "golang.go@0.58.0"
      ]
    }
  }
}
JSON
    list_entries "devcontainer.json"
    [ "${status}" -eq 0 ]
    [ "${output}" = $'esbenp.prettier-vscode@12.4.0\ngolang.go@0.58.0' ]
}

@test "nothing is printed when no standard file exists" {
    list_entries ""
    [ "${status}" -eq 0 ]
    [ -z "${output}" ]
    list_entries "" --files
    [ "${status}" -eq 0 ]
    [ -z "${output}" ]
}

@test "recommendations are read and entries are de-duplicated across files in first-seen order" {
    cat > "${FIXTURE_DIR}/devcontainer.json" << 'JSON'
{ "customizations": { "vscode": { "extensions": ["a.b@1.0.0", "c.d@2.0.0"] } } }
JSON
    cat > "${FIXTURE_DIR}/extensions.json" << 'JSON'
{ "recommendations": ["c.d@2.0.0", "e.f"] }
JSON
    list_entries $'devcontainer.json\nextensions.json'
    [ "${status}" -eq 0 ]
    [ "${output}" = $'a.b@1.0.0\nc.d@2.0.0\ne.f' ]
}

@test "the standard locations are used when the file list is empty" {
    mkdir -p "${FIXTURE_DIR}/.devcontainer/cursor" "${FIXTURE_DIR}/.vscode"
    echo '{ "customizations": { "vscode": { "extensions": ["a.b@1.0.0"] } } }' > "${FIXTURE_DIR}/.devcontainer/devcontainer.json"
    echo '{ "customizations": { "vscode": { "extensions": ["x.y"] } } }' > "${FIXTURE_DIR}/.devcontainer/cursor/devcontainer.json"
    echo '{ "recommendations": ["c.d"] }' > "${FIXTURE_DIR}/.vscode/extensions.json"
    list_entries ""
    [ "${status}" -eq 0 ]
    [ "${output}" = $'a.b@1.0.0\nc.d\nx.y' ]
}
