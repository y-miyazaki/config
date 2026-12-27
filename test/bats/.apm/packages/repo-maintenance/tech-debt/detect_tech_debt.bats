#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031,SC2034,SC2154

# Tests for .apm/packages/repo-maintenance/.apm/skills/tech-debt/scripts/detect_tech_debt.sh
#
# Use cases:
# - detect_tech_debt defaults to scope all and skips on empty fixture repo
# - detect_tech_debt rejects unknown --scope
# - detect_tech_debt range without --since returns error JSON exit 1
# - detect_tech_debt emits marker and dependency signals
# - detect_tech_debt keeps only signals inside --paths paths and globs and skips when none remain
# - detect_tech_debt rejects --paths without a value
# - detect_tech_debt emits broken_doc_ref via markdown-link-check (node+network on first run)
# - detect_tech_debt emits error JSON when jq is missing
# - detect_tech_debt emits stale_doc when TECH_DEBT_STALE_DAYS is zero
# - detect_tech_debt emits churn hotspots for frequently edited files
# - detect_tech_debt emits churn hotspots for a non-ASCII path
# - detect_tech_debt warns and continues when TECH_DEBT_SKIP_MLC=true
# - detect_tech_debt emits agent_report_file and previous_report enrich fields
# - detect_tech_debt previous_report excludes today's dated report file
# - detect_tech_debt honors TECH_DEBT_DIR for agent_report_file path
# - detect_tech_debt previous_report falls back to legacy tech-debt directory
# - detect_tech_debt accepts --scope staged for loop-detect parity
# - detect_tech_debt staged scope is noop without running sensors
# - detect_tech_debt truncates dependency signals when dep cap is reached
# - detect_tech_debt emits one tracked_artifact signal per directory of tracked build artifacts
# - detect_tech_debt emits no tracked_artifact signal for source-only or untracked files
# - detect_tech_debt honors TECH_DEBT_ARTIFACT_EXTENSIONS and reports repository-root artifacts under path dot
# - detect_tech_debt excludes vendored node_modules from tracked_artifact signals
# - detect_tech_debt caps tracked_artifact signals independently of the dependency cap and warns on truncation
# - detect_tech_debt reads tracked paths NUL-delimited so non-ASCII artifact names keep their path and size
# - detect_tech_debt trims and skips empty TECH_DEBT_ARTIFACT_EXTENSIONS entries
# - detect_tech_debt matches artifact extensions case-insensitively, accepts a leading dot, and escapes regex metacharacters
# - detect_tech_debt sums tracked blob sizes rather than work-tree file sizes
# - detect_tech_debt excludes vendored apm_modules and .terraform from tracked_artifact signals
# - detect_tech_debt applies the shared path exclusions (agent dirs, extra prunes) to tracked_artifact while keeping build output and tracked-but-ignored files

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

DETECT_SCRIPT="$(apm_skill_script_path tech-debt detect_tech_debt.sh)"

@test "detect_tech_debt accepts --scope staged and returns noop JSON" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/src"
    printf 'package main\n// TODO: staged scope\nfunc main() {}\n' > "${GIT_TEST_REPO}/src/app.go"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope staged"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "staged" ""
    run jq -e '.skip == true and (.signals | length) == 0 and (.hotspots | length) == 0' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt agent_report_file matches UTC date pattern" {
    git_test_repo_setup
    printf 'ok\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add README.md
    git_test_repo_git commit -q -m "chore: init"
    local expected_date
    expected_date="$(date -u +%Y-%m-%d)"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    [[ $output == *"\"agent_report_file\": \"docs/report/tech-debt/${expected_date}.md\""* ]] \
        || [[ $output == *"\"agent_report_file\":\"docs/report/tech-debt/${expected_date}.md\""* ]]
}

@test "detect_tech_debt applies shared path exclusions to tracked_artifact but keeps build output" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/.agents/skills/x" "${GIT_TEST_REPO}/fixtures" "${GIT_TEST_REPO}/dist" "${GIT_TEST_REPO}/build"
    printf 'zip\n' > "${GIT_TEST_REPO}/.agents/skills/x/a.zip"
    printf 'zip\n' > "${GIT_TEST_REPO}/fixtures/sample.zip"
    printf 'zip\n' > "${GIT_TEST_REPO}/dist/app.zip"
    printf 'zip\n' > "${GIT_TEST_REPO}/build/app.zip"
    printf 'build/\n' > "${GIT_TEST_REPO}/.gitignore"
    git_test_repo_git add -f .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env REPO_PATHS_EXTRA_PRUNES=fixtures TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact") | .path] == ["build", "dist"]' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt defaults to scope all and skips on empty fixture repo" {
    git_test_repo_setup
    printf 'ok\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add README.md
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    jq -e '.skip == true' <<< "${output}"
}

@test "detect_tech_debt emits broken_doc_ref for missing relative markdown link" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Doc\n\nSee [missing](./nope.md)\n' > "${GIT_TEST_REPO}/docs/index.md"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    if [[ $output == *'"broken_doc_ref"'* ]]; then
        assert_detect_tech_debt_ok_json "${output}" "all" ""
    else
        [[ $output == *'docs link sensor skipped'* ]]
        jq -e '.status == "ok" and (.warnings | type == "array") and (.warnings | length) > 0' <<< "${output}"
    fi
}

@test "detect_tech_debt emits churn hotspot for frequently edited file" {
    git_test_repo_setup
    printf 'v1\n' > "${GIT_TEST_REPO}/hot.txt"
    git_test_repo_git add hot.txt
    git_test_repo_git commit -q -m "c1"
    local i
    for i in 2 3 4 5 6; do
        echo "v${i}" >> "${GIT_TEST_REPO}/hot.txt"
        git_test_repo_git add hot.txt
        git_test_repo_git commit -q -m "c${i}"
    done
    # Prefer N.days — bare Nd is not reliable git --since approxidate (flaky empty log).
    git_test_repo_run "env TECH_DEBT_CHURN_MIN=5 TECH_DEBT_CHURN_WINDOW=365.days TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"metric": "churn"'* ]] || [[ $output == *'"metric":"churn"'* ]]
    [[ $output == *'hot.txt'* ]]
}

@test "detect_tech_debt emits churn hotspot for a non-ASCII path" {
    git_test_repo_setup
    git_test_repo_git config core.quotePath true
    local i
    for i in 1 2 3 4 5; do
        echo "v${i}" > "${GIT_TEST_REPO}/日本.txt"
        git_test_repo_git add -A
        git_test_repo_git commit -q -m "c${i}"
    done
    git_test_repo_run "env TECH_DEBT_CHURN_MIN=5 TECH_DEBT_CHURN_WINDOW=365.days TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    jq -e '[.hotspots[] | select(.path == "日本.txt")] | length == 1' <<< "${output}"
}

@test "detect_tech_debt emits eol_hint when TECH_DEBT_EOL_MODULES matches go.mod require" {
    git_test_repo_setup
    cat > "${GIT_TEST_REPO}/go.mod" << 'EOF'
module example.com/app

go 1.22

require github.com/old/lib v1.2.3
EOF
    git_test_repo_git add go.mod
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_EOL_MODULES='github.com/old/lib' bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"eol_hint"'* ]]
}

@test "detect_tech_debt emits error JSON when jq is missing" {
    local fakebin exe base dir

    fakebin="${BATS_TEST_TMPDIR}/fakebin"
    mkdir -p "${fakebin}"
    for dir in /usr/bin /bin; do
        for exe in "${dir}"/*; do
            base="$(basename "${exe}")"
            [[ ${base} == "jq" ]] && continue
            [[ -e "${fakebin}/${base}" ]] && continue
            ln -sf "${exe}" "${fakebin}/${base}"
        done
    done

    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_commit "chore: init"
    run env PATH="${fakebin}" bash "${DETECT_SCRIPT}" --scope all
    [ "$status" -eq 1 ]
    run jq -e '.status == "error" and (.message | contains("Missing required tools"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt emits no tracked_artifact signal when only source files are tracked" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/src"
    printf 'package main\n// TODO: keep repo non-empty\n' > "${GIT_TEST_REPO}/src/app.go"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 0' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt emits one tracked_artifact signal per directory of tracked build artifacts" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/out" "${GIT_TEST_REPO}/src"
    printf 'zip-a\n' > "${GIT_TEST_REPO}/out/a.zip"
    printf 'zip-b\n' > "${GIT_TEST_REPO}/out/b.zip"
    printf 'jar\n' > "${GIT_TEST_REPO}/out/c.jar"
    printf 'ok\n' > "${GIT_TEST_REPO}/src/app.txt"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1
        and .[0].path == "out"
        and .[0].source == "git_ls_files"
        and .[0].hint == "operational"
        and (.[0].snippet | test("^3 tracked build artifacts"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt emits stale_doc when TECH_DEBT_STALE_DAYS is zero" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Old\n' > "${GIT_TEST_REPO}/docs/old.md"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_STALE_DAYS=0 TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"stale_doc"'* ]]
}

@test "detect_tech_debt emits todo_comment and fixme marker signals" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/src"
    printf 'package main\n// TODO: extract helper\n// FIXME: handle nil\nfunc main() {}\n' \
        > "${GIT_TEST_REPO}/src/main.go"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope all"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    jq -e '.skip == false' <<< "${output}"
    [[ $output == *'"todo_comment"'* ]]
    [[ $output == *'"fixme"'* ]]
}

@test "detect_tech_debt emits version_range for caret dependency in package.json" {
    git_test_repo_setup
    printf '%s\n' '{"name":"x","dependencies":{"leftpad":"^1.0.0"}}' \
        > "${GIT_TEST_REPO}/package.json"
    git_test_repo_git add package.json
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"version_range"'* ]]
}

@test "detect_tech_debt excludes marker signals under report parent directory" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs/report/tech-debt" "${GIT_TEST_REPO}/src"
    printf 'package main\n// TODO: report noise\nfunc main() {}\n' \
        > "${GIT_TEST_REPO}/docs/report/tech-debt/noise.go"
    printf 'package main\n// TODO: app debt\nfunc main() {}\n' \
        > "${GIT_TEST_REPO}/src/app.go"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"todo_comment"'* ]]
    [[ $output == *'src/app.go'* ]]
    [[ $output != *'docs/report/tech-debt/noise.go'* ]]
}

@test "detect_tech_debt excludes vendored apm_modules and .terraform from tracked_artifact signals" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/apm_modules/pkg" "${GIT_TEST_REPO}/infra/.terraform/providers" "${GIT_TEST_REPO}/out"
    printf 'zip\n' > "${GIT_TEST_REPO}/apm_modules/pkg/a.zip"
    printf 'zip\n' > "${GIT_TEST_REPO}/infra/.terraform/providers/p.zip"
    printf 'zip\n' > "${GIT_TEST_REPO}/out/real.zip"
    git_test_repo_git add -f .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1 and .[0].path == "out"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt excludes vendored node_modules from tracked_artifact signals" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/node_modules/pkg" "${GIT_TEST_REPO}/out"
    printf 'zip\n' > "${GIT_TEST_REPO}/node_modules/pkg/vendored.zip"
    printf 'zip\n' > "${GIT_TEST_REPO}/out/real.zip"
    git_test_repo_git add -f .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1 and .[0].path == "out"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt honors TECH_DEBT_ARTIFACT_EXTENSIONS override" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/dist"
    printf 'blob\n' > "${GIT_TEST_REPO}/dist/pkg.custom"
    printf 'zip\n' > "${GIT_TEST_REPO}/dist/other.zip"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_ARTIFACT_EXTENSIONS='custom' TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1
        and .[0].path == "dist"
        and (.[0].snippet | test("^1 tracked build artifact"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt honors TECH_DEBT_DIR for agent_report_file path" {
    git_test_repo_setup
    local today_date
    today_date="$(date -u +%Y-%m-%d)"
    mkdir -p "${GIT_TEST_REPO}/reports/custom-debt" "${GIT_TEST_REPO}/src"
    printf 'package main\n// TODO: debt\nfunc main() {}\n' > "${GIT_TEST_REPO}/src/app.go"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_DIR='reports/custom-debt' TECH_DEBT_LEGACY_SEARCH_DIRS='' TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *"\"agent_report_file\": \"reports/custom-debt/${today_date}.md\""* ]] \
        || [[ $output == *"\"agent_report_file\":\"reports/custom-debt/${today_date}.md\""* ]]
}

@test "detect_tech_debt ignores artifact-like files that are not tracked" {
    git_test_repo_setup
    printf 'ok\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add README.md
    git_test_repo_git commit -q -m "chore: init"
    printf 'zip\n' > "${GIT_TEST_REPO}/untracked.zip"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output != *'tracked_artifact'* ]]
}

@test "detect_tech_debt ignores empty and blank TECH_DEBT_ARTIFACT_EXTENSIONS entries" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/out"
    printf 'note\n' > "${GIT_TEST_REPO}/notes."
    printf 'zip\n' > "${GIT_TEST_REPO}/out/a.zip"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_ARTIFACT_EXTENSIONS=', zip,, ' TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1 and .[0].path == "out"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt keeps dependency signals when marker cap is reached" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/src"
    local file_idx todo_idx
    for file_idx in $(seq 1 6); do
        {
            printf 'package main\n'
            for todo_idx in $(seq 1 10); do
                printf '// TODO: marker %s-%s\n' "${file_idx}" "${todo_idx}"
            done
            printf 'func main() {}\n'
        } > "${GIT_TEST_REPO}/src/file${file_idx}.go"
    done
    cat > "${GIT_TEST_REPO}/go.mod" << 'EOF'
module example.com/app

go 1.22

require github.com/old/lib v1.2.3
EOF
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_EOL_MODULES='github.com/old/lib' bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"marker signals truncated"'* ]]
    [[ $output == *'"eol_hint"'* ]]
}

@test "detect_tech_debt keeps tracked_artifact signals when dep cap is reached" {
    git_test_repo_setup
    local dep_idx
    {
        printf '{\n  "name": "dep-cap-artifact",\n  "dependencies": {\n'
        for dep_idx in $(seq 0 54); do
            printf '    "pkg%d": "^1.0.0"' "${dep_idx}"
            if [[ ${dep_idx} -lt 54 ]]; then
                printf ',\n'
            else
                printf '\n'
            fi
        done
        printf '  }\n}\n'
    } > "${GIT_TEST_REPO}/package.json"
    mkdir -p "${GIT_TEST_REPO}/out"
    printf 'zip\n' > "${GIT_TEST_REPO}/out/app.zip"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"dependency signals truncated"'* ]]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1 and .[0].path == "out"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt matches TECH_DEBT_ARTIFACT_EXTENSIONS case-insensitively with optional leading dot" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/out"
    printf 'zip\n' > "${GIT_TEST_REPO}/out/BUNDLE.ZIP"
    printf 'jar\n' > "${GIT_TEST_REPO}/out/app.jar"
    printf 'plus\n' > "${GIT_TEST_REPO}/out/c.c++"
    printf 'other\n' > "${GIT_TEST_REPO}/out/cxc"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_ARTIFACT_EXTENSIONS='.zip, jar,c++' TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1
        and .[0].path == "out"
        and (.[0].snippet | test("^3 tracked build artifacts"))' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt previous_report empty on fresh repo" {
    git_test_repo_setup
    printf 'ok\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add README.md
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    [[ $output == *'"previous_report": ""'* ]] || [[ $output == *'"previous_report":""'* ]]
}

@test "detect_tech_debt previous_report excludes today's dated report file" {
    git_test_repo_setup
    local today_date older_report
    today_date="$(date -u +%Y-%m-%d)"
    older_report="docs/report/tech-debt/2020-01-01.md"
    mkdir -p "${GIT_TEST_REPO}/docs/report/tech-debt"
    printf '# today\n' > "${GIT_TEST_REPO}/docs/report/tech-debt/${today_date}.md"
    printf '# older\n' > "${GIT_TEST_REPO}/${older_report}"
    printf 'ok\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    [[ $output == *"\"previous_report\": \"${older_report}\""* ]] \
        || [[ $output == *"\"previous_report\":\"${older_report}\""* ]]
    [[ $output != *"\"previous_report\": \"docs/report/tech-debt/${today_date}.md\""* ]]
    [[ $output != *"\"previous_report\":\"docs/report/tech-debt/${today_date}.md\""* ]]
}

@test "detect_tech_debt previous_report falls back to legacy tech-debt directory" {
    git_test_repo_setup
    local today_date legacy_report
    today_date="$(date -u +%Y-%m-%d)"
    legacy_report="docs/report/tech-debt/2020-06-01.md"
    mkdir -p "${GIT_TEST_REPO}/docs/report/tech-debt"
    printf '# legacy\n' > "${GIT_TEST_REPO}/${legacy_report}"
    printf 'ok\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    [[ $output == *"\"previous_report\": \"${legacy_report}\""* ]] \
        || [[ $output == *"\"previous_report\":\"${legacy_report}\""* ]]
    [[ $output == *"\"agent_report_file\": \"docs/report/tech-debt/${today_date}.md\""* ]] \
        || [[ $output == *"\"agent_report_file\":\"docs/report/tech-debt/${today_date}.md\""* ]]
}

@test "detect_tech_debt previous_report picks latest dated md when older reports exist" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs/report/tech-debt"
    printf '# older\n' > "${GIT_TEST_REPO}/docs/report/tech-debt/2020-01-01.md"
    printf '# newer\n' > "${GIT_TEST_REPO}/docs/report/tech-debt/2021-06-15.md"
    printf 'ok\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "all" ""
    [[ $output == *'"previous_report": "docs/report/tech-debt/2021-06-15.md"'* ]] \
        || [[ $output == *'"previous_report":"docs/report/tech-debt/2021-06-15.md"'* ]]
}

@test "detect_tech_debt range without --since returns error JSON exit 1" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_git add file.txt
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope range"
    [ "$status" -eq 1 ]
    assert_detect_tech_debt_error_json "${output}" "requires --since"
}

@test "detect_tech_debt keeps only signals inside --paths paths and globs and skips when none remain" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/src" "${GIT_TEST_REPO}/lib"
    printf 'package main\n// TODO: in src\n' > "${GIT_TEST_REPO}/src/a.go"
    printf 'package lib\n// TODO: in lib\n' > "${GIT_TEST_REPO}/lib/b.go"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}' --paths src"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[].path] == ["src/a.go"] and .skip == false' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}' --paths '**/b.go'"
    run jq -e '[.signals[].path] == ["lib/b.go"]' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}' --paths nope"
    run jq -e '(.signals | length) == 0 and (.hotspots | length) == 0 and .skip == true' <<< "${output}"
    [ "$status" -eq 0 ]
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}' --paths ''"
    run jq -e '(.signals | map(.path) | sort) == ["lib/b.go", "src/a.go"]' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt rejects --paths without a value" {
    git_test_repo_setup
    git_test_repo_run "bash '${DETECT_SCRIPT}' --paths"
    [ "$status" -eq 1 ]
    run jq -e '.status == "error"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt rejects unknown --scope" {
    git_test_repo_setup
    touch "${GIT_TEST_REPO}/file.txt"
    git_test_repo_git add file.txt
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "bash '${DETECT_SCRIPT}' --scope weird"
    [ "$status" -eq 1 ]
    assert_detect_tech_debt_error_json "${output}" "scope"
}

@test "detect_tech_debt reports repository-root tracked artifacts under path dot" {
    git_test_repo_setup
    printf 'zip\n' > "${GIT_TEST_REPO}/bundle.zip"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1 and .[0].path == "."' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt reports tracked_artifact path and bytes for non-ASCII file names" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/out"
    printf 'zip\n' > "${GIT_TEST_REPO}/out/日本語.zip"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 1
        and .[0].path == "out"
        and .[0].snippet == "1 tracked build artifact (4 bytes)"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt returns error when not inside a git repository" {
    local no_git_dir="${BATS_TEST_TMPDIR}/no-git"
    mkdir -p "${no_git_dir}"
    run bash -c "cd '${no_git_dir}' && bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 1 ]
    assert_detect_tech_debt_error_json "${output}" "Not a git repository"
}

@test "detect_tech_debt staged scope is noop without running sensors" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/src"
    printf 'package main\nfunc main() {}\n' > "${GIT_TEST_REPO}/src/tracked.go"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    printf 'package main\n// TODO: unstaged working tree\nfunc main() {}\n' > "${GIT_TEST_REPO}/src/tracked.go"
    git_test_repo_git add src/tracked.go

    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}' --scope staged"
    [ "$status" -eq 0 ]
    assert_detect_tech_debt_ok_json "${output}" "staged" ""
    run jq -e '.skip == true and (.signals | length) == 0' <<< "${output}"
    [ "$status" -eq 0 ]
    [[ $output != *'unstaged working tree'* ]]
}

@test "detect_tech_debt stale_doc uses mtime source when only mtime exceeds threshold" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/docs"
    printf '# Old\n' > "${GIT_TEST_REPO}/docs/old.md"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    touch -d "2 years ago" "${GIT_TEST_REPO}/docs/old.md"
    git_test_repo_run "env TECH_DEBT_STALE_DAYS=30 TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"stale_doc"'* ]]
    [[ $output == *'"source": "mtime"'* ]] || [[ $output == *'"source":"mtime"'* ]]
    [[ $output == *'(mtime)'* ]]
}

@test "detect_tech_debt sums tracked blob sizes even when the work-tree file is deleted" {
    git_test_repo_setup
    mkdir -p "${GIT_TEST_REPO}/out"
    printf '12345678\n' > "${GIT_TEST_REPO}/out/a.zip"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    rm -f "${GIT_TEST_REPO}/out/a.zip"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | .[0].snippet == "1 tracked build artifact (9 bytes)"' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt truncates dependency signals when dep cap is reached" {
    git_test_repo_setup
    local dep_idx
    {
        printf '{\n  "name": "dep-cap-test",\n  "dependencies": {\n'
        for dep_idx in $(seq 0 54); do
            printf '    "pkg%d": "^1.0.0"' "${dep_idx}"
            if [[ ${dep_idx} -lt 54 ]]; then
                printf ',\n'
            else
                printf '\n'
            fi
        done
        printf '  }\n}\n'
    } > "${GIT_TEST_REPO}/package.json"
    git_test_repo_git add package.json
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"dependency signals truncated"'* ]]
    [[ $output == *'"version_range"'* ]]
}

@test "detect_tech_debt truncates tracked_artifact signals with a warning when artifact cap is reached" {
    git_test_repo_setup
    local dir_idx
    for dir_idx in $(seq 0 54); do
        mkdir -p "${GIT_TEST_REPO}/out/d${dir_idx}"
        printf 'zip\n' > "${GIT_TEST_REPO}/out/d${dir_idx}/a.zip"
    done
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"tracked_artifact signals truncated"'* ]]
    run jq -e '[.signals[] | select(.kind == "tracked_artifact")] | length == 50' <<< "${output}"
    [ "$status" -eq 0 ]
}

@test "detect_tech_debt warns and continues when TECH_DEBT_SKIP_MLC=true" {
    git_test_repo_setup
    printf '# x\n' > "${GIT_TEST_REPO}/README.md"
    git_test_repo_git add .
    git_test_repo_git commit -q -m "chore: init"
    git_test_repo_run "env TECH_DEBT_SKIP_MLC=true bash '${DETECT_SCRIPT}'"
    [ "$status" -eq 0 ]
    [[ $output == *'"warnings"'* ]]
}
