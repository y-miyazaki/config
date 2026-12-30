#!/usr/bin/env bats

# Tests for the checksum-coupled tool pins of .github/workflows/*.yaml and the Renovate manager that updates them
#
# Use cases:
# - a tool pinned with a v installs from an asset name without the v (strip_v_prefix)
# - no Renovate rule disables or automerges the checksum-coupled updates
# - the Renovate manager matches every checksum input except the JARs without a GitHub release asset, and rewrites version, checksum and comment together

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    ROOT="$(bats_workspace_root)"
}

@test "a tool pinned with a v installs from an asset name without the v (strip_v_prefix)" {
    run python3 -I - "${ROOT}" << 'PY'
import re, sys
from pathlib import Path

checked = 0
for path in sorted(Path(sys.argv[1], ".github/workflows").glob("c[id]-*.yaml")):
    text = path.read_text()
    for step in re.split(r"(?m)^      - name: ", text)[1:]:
        name = re.search(r"version: \$\{\{ (?:env|inputs)\.(\w+_VERSION|\w+_version) \}\}", step)
        if "/github-release-install@" not in step or not name:
            continue
        default = re.search(rf"(?m)^      {name[1].lower()}:\n        default: \"(v?)[\d.]+\"", text)
        pattern = re.search(r"asset_pattern: (.*)", step)
        if default and default[1] and (pattern is None or "{version}" in pattern[1]):
            checked += 1
            assert 'strip_v_prefix: "true"' in step, f"{path.name}: {name[1]}"
assert checked > 0
PY
    echo "${output}"
    [ "${status}" -eq 0 ]
}

@test "no Renovate rule disables or automerges the checksum-coupled updates" {
    run jq -e '
        ([.packageRules[] | select(.enabled == false)] | length) == 0
        and (.packageRules | last | .matchDatasources == ["github-release-attachments"] and .automerge == false)
    ' "${ROOT}/renovate/github-actions-tool-version.json"
    [ "${status}" -eq 0 ]
    # A repo-local rule is applied after the preset, so it must not list the CI tool again.
    run jq -e '[.packageRules[] | select(.automerge == true) | .matchPackageNames // [] | index("microsoft/apm")] | all(. == null)' "${ROOT}/.github/renovate.json"
    [ "${status}" -eq 0 ]
}

@test "the Renovate manager matches every checksum input and rewrites version, checksum and comment together" {
    run python3 -I - "${ROOT}" << 'PY'
import json, re, sys
from pathlib import Path

root = Path(sys.argv[1])
managers = json.loads((root / "renovate/github-actions-tool-version.json").read_text())["customManagers"]
managers = [m for m in managers if m["datasourceTemplate"] == "github-release-attachments"]
assert len(managers) == 1
regex = re.compile(managers[0]["matchStrings"][0].replace("(?<", "(?P<"))

checked = 0
for path in sorted((root / ".github/workflows").glob("*.yaml")):
    text = path.read_text()
    tools = re.findall(r"(?m)^      (\w+)_checksum:$", text)
    if path.name == "cd-aws-schemaspy.yaml":
        # Renovate cannot compute these digests: update_jar_checksums.sh refreshes them, tool-version-alignment.bats checks them
        jars = {"aws_sdk_core", "jdbc_mysql", "jdbc_postgresql", "jdbc_redshift"}
        assert jars <= set(tools), path.name
        tools = [tool for tool in tools if tool not in jars]
    matches = {re.match(r"(\w+)_checksum:", m[0])[1]: m for m in regex.finditer(text)}
    assert sorted(matches) == sorted(tools), f"{path.name}: {tools} != {sorted(matches)}"
    for tool, m in matches.items():
        checked += 1
        old, digest = m["currentValue"], m["currentDigest"]
        new = ("v" if old.startswith("v") else "") + "987.65.4"
        # Renovate replaces every occurrence of the current value and digest inside the match.
        out = m[0].replace(old, new).replace(digest, "f" * 64)
        where = f"{path.name}: {tool}"
        assert re.search(rf'\b{tool}_version:\n\s+default: "{re.escape(new)}"$', out), f"{where}: version default differs from the release tag {old}"
        assert f"/{m['depName']}/releases/download/{new}/" in out, where
        assert old.lstrip("v") not in out, f"{where}: {old} is left in the pin"
        assert digest not in out, where
assert checked > 0
PY
    echo "${output}"
    [ "${status}" -eq 0 ]
}
