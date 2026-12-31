#!/usr/bin/env bats

# Tests that a tool pinned in several places has one version, and that Renovate updates every place
#
# Use cases:
# - the JARs of scripts/db and cd-aws-schemaspy have the same version and digest, and every version is pinned
# - the Node.js inputs of workflows and actions equal the node version of mise.toml
# - the repo-local Renovate managers match every place of their dependency
# - the cloud setup script pins the same mise version as the Dockerfile

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
}

@test "the JARs of scripts/db and cd-aws-schemaspy have the same version and digest, and every version is pinned" {
    # shellcheck source=/dev/null
    source "${ROOT}/scripts/db/lib/pinned_download.sh"
    local workflow="${ROOT}/.github/workflows/cd-aws-schemaspy.yaml" name version input digest
    while read -r name version input; do
        digest=$(pinned_sha256 "$(artifact_url "${name}")") || {
            echo "${name}: no digest for ${!version}; run scripts/self/ci/update_jar_checksums.sh"
            false
        }
        grep -A1 -E "^      ${input}_version:$" "${workflow}" | grep -qF "default: \"${!version}\""
        grep -A1 -E "^      ${input}_checksum:$" "${workflow}" | grep -qF "default: \"${digest}\""
    done << 'EOF'
aws-sdk-core AWS_SDK_CORE_VERSION aws_sdk_core
mysql JDBC_VERSION_MYSQL jdbc_mysql
pgsql JDBC_VERSION_POSTGRESQL jdbc_postgresql
redshift JDBC_VERSION_REDSHIFT jdbc_redshift
EOF
    digest=$(pinned_sha256 "https://github.com/schemaspy/schemaspy/releases/download/${SCHEMASPY_DEFAULT_TAG}/schemaspy-app.jar")
    grep -qF "default: \"${SCHEMASPY_DEFAULT_TAG}\"" "${workflow}"
    grep -qF "default: \"${digest}\"" "${workflow}"
}

@test "the Node.js inputs of workflows and actions equal the node version of mise.toml" {
    local expected actual
    expected=$(sed -nE 's/^node = "([0-9.]+)".*/\1/p' "${ROOT}/mise.toml")
    [ -n "${expected}" ]
    actual=$(grep -rhA1 -E '^ +node_version:$' "${ROOT}/.github/workflows" "${ROOT}/.github/actions" | sed -nE 's/^ +default: "(.*)"/\1/p' | sort -u)
    echo "mise ${expected}, inputs ${actual}"
    [ "${actual}" = "${expected}" ]
}

@test "the repo-local Renovate managers match every place of their dependency" {
    run python3 -I - "${ROOT}" << 'PY'
import json, re, subprocess, sys
from pathlib import Path

root = Path(sys.argv[1])
files = subprocess.run(["git", "-C", root, "ls-files"], capture_output=True, text=True, check=True).stdout.split("\n")
expected = {
    "aws/session-manager-plugin": 1,
    "com.amazon.redshift:redshift-jdbc42": 2,
    "com.amazonaws:aws-java-sdk-core": 2,
    "com.mysql:mysql-connector-j": 2,
    "org.postgresql:postgresql": 2,
    "schemaspy/schemaspy": 1,
}
found = {}
for m in json.loads((root / ".github/renovate.json").read_text())["customManagers"]:
    regex = re.compile(m["matchStrings"][0].replace("(?<", "(?P<"))
    for pattern in m["managerFilePatterns"]:
        for name in files:
            if re.search(pattern.strip("/"), name):
                for hit in regex.finditer((root / name).read_text()):
                    found[m["depNameTemplate"]] = found.get(m["depNameTemplate"], 0) + 1
                    if "currentDigest" in hit.groupdict():
                        # The tag is rewritten in the constant and in the pinned URL.
                        assert hit[0].count(hit["currentValue"]) == 2, name
found.pop("@anthropic-ai/claude-code")
assert found == expected, found
PY
    echo "${output}"
    [ "${status}" -eq 0 ]
}

@test "the cloud setup script pins the same mise version as the Dockerfile" {
    local docker cloud
    docker=$(sed -nE 's/^ARG MISE_VERSION=(v[0-9.]+)$/\1/p' "${ROOT}/env/common/Dockerfile")
    cloud=$(sed -nE 's/^MISE_VERSION=(v[0-9.]+)$/\1/p' "${ROOT}/env/example/claude/setup.sh")
    echo "Dockerfile ${docker}, setup.sh ${cloud}"
    [ -n "${docker}" ]
    [ "${docker}" = "${cloud}" ]
}
