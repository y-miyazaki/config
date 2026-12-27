#!/bin/bash
#######################################
# Description: Mechanical validation of loop maker agent-output.txt
#
# Usage: source "${SCRIPT_DIR}/internal/_init.sh"
#        check_agent_report_run <output_file> <changed_files_newline> <agent_report_check>
#
# Output:
# - Prints violation lines to stdout (empty when valid)
#
# Design Rules:
# - Deterministic checks only; runs before the LLM checker
# - Applies only when the caller sets agent_report_check (paths | commits); empty skips all checks
#######################################

#######################################
# check_agent_report_blob_url_for_path: Build a blob URL for a repository path
#
# Globals:
#   BRANCH - Fix branch name (optional)
#   GITHUB_REPOSITORY - owner/repo (optional)
#   GITHUB_SERVER_URL - GitHub host (default https://github.com)
#   RECONCILE_BLOB_REF - Blob ref override (optional)
#
# Arguments:
#   $1 - Repository-relative file path
#
# Outputs:
#   Blob URL to stdout
#
# Returns:
#   0 when base and ref are set; 1 otherwise
#
#######################################
function check_agent_report_blob_url_for_path {
    local path="$1"
    local ref="${RECONCILE_BLOB_REF:-${BRANCH:-}}"
    local base repo="${GITHUB_REPOSITORY:-}"

    [[ -n ${ref} && -n ${repo} ]] || return 1
    base="${GITHUB_SERVER_URL:-https://github.com}"
    base="${base%/}/${repo}"
    printf '%s/blob/%s/%s' "${base}" "${ref}" "${path}"
}

#######################################
# check_agent_report_deferred_subsection: Return deferred Summary subsection name for skill
#
# Globals:
#   None
#
# Arguments:
#   $1 - Report check mode (caller agent_report_check)
#
# Outputs:
#   Subsection title without hashes to stdout
#
# Returns:
#   0 on success
#
#######################################
function check_agent_report_deferred_subsection {
    case "${1:-}" in
        commits) printf '%s' "Skipped" ;;
        *) printf '%s' "Deferred" ;;
    esac
}

#######################################
# check_agent_report_extract_subsection_table_col1: Extract first column values from a ### subsection table
#
# Globals:
#   None
#
# Arguments:
#   $1 - Agent output file path
#   $2 - Subsection title without hashes (e.g. Changes)
#
# Outputs:
#   Cell values one per line
#
# Returns:
#   0 on success
#
#######################################
function check_agent_report_extract_subsection_table_col1 {
    local output_file="$1"
    local subsection="$2"

    # The header row is the row directly before the separator row, so it is
    # dropped structurally; matching header words by name would either miss
    # headers such as "Commit range" or drop real paths such as Rootfs/x.sh.
    awk -v sec="${subsection}" '
        $0 ~ "^### " sec "[[:space:]]*$" { in_sec = 1; next }
        in_sec && /^### / { exit }
        in_sec && /^## / { exit }
        in_sec && /^\|/ {
            if ($0 ~ /^\|[[:space:]]*[-:]+/) { pending = ""; next }
            if (pending != "") print pending
            pending = ""
            n = split($0, cells, "|")
            val = cells[2]
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", val)
            gsub(/`/, "", val)
            if (val == "" || val == "—" || val == "-" || val == "_None_") next
            pending = val
            next
        }
        in_sec && pending != "" { print pending; pending = "" }
        END { if (pending != "") print pending }
    ' "${output_file}"
}

#######################################
# check_agent_report_format_reconcile_changes_row: Render a reconcile placeholder Changes row
#
# Globals:
#   None (delegates to check_agent_report_blob_url_for_path)
#
# Arguments:
#   $1 - Repository-relative file path
#
# Outputs:
#   Markdown table row to stdout
#
# Returns:
#   0 on success
#
#######################################
function check_agent_report_format_reconcile_changes_row {
    local path="$1"
    local url

    if url="$(check_agent_report_blob_url_for_path "${path}" 2> /dev/null)"; then
        printf '| [%s](%s) | Updated in an earlier loop attempt | See branch diff |' "${path}" "${url}"
    else
        printf '| %s | Updated in an earlier loop attempt | See branch diff |' "\`${path}\`"
    fi
}

#######################################
# check_agent_report_is_survey_output: Return whether output is survey-shaped
#
# Globals:
#   None
#
# Arguments:
#   $1 - Agent output file path
#   $2 - Changed files (newline-separated, repository-relative)
#
# Outputs:
#   None
#
# Returns:
#   0 when survey-shaped; 1 when apply-shaped
#
#######################################
function check_agent_report_is_survey_output {
    local output_file="$1"
    local changed_files="$2"

    if [[ -n ${changed_files} ]]; then
        return 1
    fi
    if grep -qE '^### Changes[[:space:]]*$' "${output_file}"; then
        return 1
    fi
    return 0
}

#######################################
# check_agent_report_normalize_path: Normalize a path cell for comparison
#
# Description:
#   A cell that names a changed path in full wins, so a path with spaces is kept whole;
#   otherwise everything after the first space is a symbol suffix and is dropped.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Raw path cell (may include symbol suffix)
#   $2 - Changed files (newline-separated, repository-relative; optional)
#
# Outputs:
#   Normalized repository-relative path
#
# Returns:
#   0 on success
#
#######################################
function check_agent_report_normalize_path {
    local raw="$1"
    local changed_files="${2:-}"
    local full="${raw//\`/}"

    if [[ ${full} =~ ^\[(.*)\]\(.+\)$ ]]; then
        full="${BASH_REMATCH[1]}"
    fi
    full="${full#./}"
    if [[ -n ${full} ]] && grep -qxF -- "${full}" <<< "${changed_files}"; then
        printf '%s' "${full}"
        return 0
    fi

    raw="${raw%% *}"
    raw="${raw#./}"
    raw="${raw//\`/}"
    if [[ ${raw} =~ ^\[(.*)\]\(.+\)$ ]]; then
        raw="${BASH_REMATCH[1]}"
    fi
    printf '%s' "${raw}"
}

#######################################
# check_agent_report_reconcile_with_branch_diff: Append missing branch-diff paths to Changes table
#
# Description:
#   On multi-attempt loops the maker may document only the current attempt's
#   edits while the checker checks the cumulative branch diff. Add placeholder rows
#   for omitted paths so mechanical validation reflects git truth.
#
# Globals:
#   None
#
# Arguments:
#   $1 - Agent output file path (modified in place)
#   $2 - Changed files (newline-separated, repository-relative)
#   $3 - Report check mode (caller agent_report_check)
#
# Outputs:
#   None
#
# Returns:
#   0 on success
#
#######################################
function check_agent_report_reconcile_with_branch_diff {
    local output_file="$1"
    local changed_files="$2"
    local agent_report_check="$3"
    local path norm changed_path found
    local -r primary="Changes"
    local -a change_paths=() missing_paths=()

    if ! check_agent_report_requires_check "${agent_report_check}"; then
        return 0
    fi
    if [[ ! -f ${output_file} || -z ${changed_files} ]]; then
        return 0
    fi
    if check_agent_report_is_survey_output "${output_file}" "${changed_files}"; then
        return 0
    fi
    if ! check_agent_report_uses_path_changes_table "${agent_report_check}"; then
        return 0
    fi

    mapfile -t change_paths < <(check_agent_report_extract_subsection_table_col1 "${output_file}" "${primary}")

    while IFS= read -r changed_path; do
        [[ -z ${changed_path} ]] && continue
        changed_path="${changed_path#./}"
        found=false
        for path in "${change_paths[@]}"; do
            [[ -z ${path} ]] && continue
            if [[ $(check_agent_report_normalize_path "${path}" "${changed_files}") == "${changed_path}" ]]; then
                found=true
                break
            fi
        done
        if [[ ${found} == false ]]; then
            missing_paths+=("${changed_path}")
        fi
    done <<< "${changed_files}"

    if [[ ${#missing_paths[@]} -eq 0 ]]; then
        return 0
    fi

    local -a reconcile_rows=()
    local missing_path
    for missing_path in "${missing_paths[@]}"; do
        reconcile_rows+=("$(check_agent_report_format_reconcile_changes_row "${missing_path}")")
    done

    python3 - "${output_file}" "${primary}" "${reconcile_rows[@]}" << 'PY'
import sys
from pathlib import Path

output_path = Path(sys.argv[1])
primary = sys.argv[2]
rows = sys.argv[3:]
text = output_path.read_text(encoding="utf-8")
section_header = f"### {primary}"
if section_header not in text:
    insert_at = text.find("## Verification")
    block = (
        "## Summary\n\n"
        f"{section_header}\n\n"
        "| Target | What was wrong | What changed |\n"
        "| ------ | -------------- | ------------ |\n"
        + "\n".join(rows)
        + "\n\n"
    )
    if insert_at == -1:
        text = text.rstrip() + "\n\n" + block
    else:
        text = text[:insert_at] + block + text[insert_at:]
    output_path.write_text(text, encoding="utf-8")
    sys.exit(0)

lines = text.splitlines()
out = []
in_section = False
inserted = False
table_buf = []
section_re = section_header


def flush_table():
    if not table_buf:
        return
    out.extend(table_buf)
    table_buf.clear()


def finish_changes_section():
    global inserted
    if not table_buf:
        if not inserted and rows:
            out.extend(rows)
            inserted = True
        return
    if not inserted and rows:
        table_buf.extend(rows)
        inserted = True
    out.extend(table_buf)
    table_buf.clear()


for line in lines:
    if line.strip() == section_re:
        in_section = True
        out.append(line)
        continue
    if in_section and (line.startswith("### ") or line.startswith("## ")):
        finish_changes_section()
        in_section = False
        out.append(line)
        continue
    if in_section and line.lstrip().startswith("|"):
        table_buf.append(line)
        continue
    if in_section and line.strip() == "":
        out.append(line)
        continue
    if in_section:
        flush_table()
        out.append(line)
        continue
    out.append(line)

if in_section:
    finish_changes_section()

output_path.write_text("\n".join(out) + ("\n" if text.endswith("\n") else ""), encoding="utf-8")
PY
}

#######################################
# check_agent_report_requires_check: Return whether the caller opted into fix-report format checks
#
# Globals:
#   None
#
# Arguments:
#   $1 - Report check mode (caller agent_report_check)
#
# Outputs:
#   None
#
# Returns:
#   0 when format checks apply; 1 otherwise
#
#######################################
function check_agent_report_requires_check {
    case "${1:-}" in
        commits | paths) return 0 ;;
        *) return 1 ;;
    esac
}

#######################################
# check_agent_report_run: Validate maker output format and diff consistency
#
# Globals:
#   None
#
# Arguments:
#   $1 - Agent output file path
#   $2 - Changed files (newline-separated, repository-relative)
#   $3 - Report check mode (caller agent_report_check)
#
# Outputs:
#   Violation lines to stdout (empty when valid)
#
# Returns:
#   0 when valid; 1 when violations were printed
#
#######################################
function check_agent_report_run {
    local output_file="$1"
    local changed_files="$2"
    local agent_report_check="$3"
    local deferred survey=false
    local -r primary="Changes"
    local -a violations=()
    local path norm changed_path
    local -a change_paths=() deferred_paths=()

    if ! check_agent_report_requires_check "${agent_report_check}"; then
        return 0
    fi
    if [[ ! -f ${output_file} ]]; then
        printf '%s\n' "Missing agent-output.txt for format validation"
        return 1
    fi

    if check_agent_report_is_survey_output "${output_file}" "${changed_files}"; then
        survey=true
    fi

    for heading in Overview Summary; do
        if ! grep -qE "^## ${heading}[[:space:]]*$" "${output_file}"; then
            violations+=("Missing ## ${heading} in agent output")
        fi
    done

    if [[ ${survey} == true ]]; then
        if grep -qE '^### Changes[[:space:]]*$' "${output_file}"; then
            violations+=("Survey output must not include ### Changes")
        fi
        if grep -qE '^### Deferred[[:space:]]*$' "${output_file}"; then
            violations+=("Survey output must not include ### Deferred; use ### Watch")
        fi
        if grep -qE '^### Skipped[[:space:]]*$' "${output_file}"; then
            violations+=("Survey output must not include ### Skipped")
        fi
        if grep -qE '^## Verification[[:space:]]*$' "${output_file}"; then
            violations+=("Survey output must not include ## Verification")
        fi
        if [[ -n ${changed_files} ]]; then
            violations+=("Survey output must not accompany a non-empty branch diff")
        fi
    else
        if ! grep -qE '^## Verification[[:space:]]*$' "${output_file}"; then
            violations+=("Missing ## Verification in agent output")
        fi
        if grep -qE '^### Candidates[[:space:]]*$' "${output_file}"; then
            violations+=("Apply output must not include ### Candidates")
        fi
        if grep -qE '^### Watch[[:space:]]*$' "${output_file}"; then
            violations+=("Apply output must not include ### Watch; fold into ### Deferred")
        fi
    fi

    if grep -qE '^### Fixes Applied[[:space:]]*$' "${output_file}"; then
        violations+=("Legacy ### Fixes Applied subsection present; use ### Changes")
    fi
    if grep -qE '^\*\*Outcome:\*\*|^Outcome:' "${output_file}"; then
        violations+=("Redundant Outcome line in agent output; use Overview + Summary tables")
    fi
    if grep -qE '^### Suggested next action[[:space:]]*$' "${output_file}"; then
        violations+=("Redundant ### Suggested next action; merge into Overview if needed")
    fi
    if grep -qE '^## Changes[[:space:]]*$' "${output_file}"; then
        violations+=("Top-level ## Changes in agent output; use ### Changes under ## Summary")
    fi
    if grep -qE '(^|[^A-Za-z0-9_-])O[123]([^A-Za-z0-9_]|$)' "${output_file}"; then
        violations+=("Internal depth tier label (O1/O2/O3) found in user-facing output")
    fi

    if [[ ${survey} == true ]]; then
        if [[ ${#violations[@]} -gt 0 ]]; then
            printf '%s\n' "${violations[@]}"
            return 1
        fi
        return 0
    fi

    deferred="$(check_agent_report_deferred_subsection "${agent_report_check}")"

    if [[ -n ${changed_files} ]] && ! grep -qE "^### ${primary}[[:space:]]*$" "${output_file}"; then
        violations+=("Missing ### ${primary} under ## Summary while branch has file changes")
    fi

    mapfile -t change_paths < <(check_agent_report_extract_subsection_table_col1 "${output_file}" "${primary}")
    if grep -qE "^### ${deferred}[[:space:]]*$" "${output_file}"; then
        mapfile -t deferred_paths < <(check_agent_report_extract_subsection_table_col1 "${output_file}" "${deferred}")
    fi

    for path in "${change_paths[@]}"; do
        [[ -z ${path} ]] && continue
        norm="$(check_agent_report_normalize_path "${path}" "${changed_files}")"
        for dep in "${deferred_paths[@]}"; do
            [[ -z ${dep} ]] && continue
            if [[ $(check_agent_report_normalize_path "${dep}" "${changed_files}") == "${norm}" ]]; then
                violations+=("Path ${norm} appears in both ### ${primary} and ### ${deferred}")
            fi
        done
    done

    if check_agent_report_uses_path_changes_table "${agent_report_check}"; then
        while IFS= read -r changed_path; do
            [[ -z ${changed_path} ]] && continue
            changed_path="${changed_path#./}"
            local found=false
            for path in "${change_paths[@]}"; do
                [[ -z ${path} ]] && continue
                if [[ $(check_agent_report_normalize_path "${path}" "${changed_files}") == "${changed_path}" ]]; then
                    found=true
                    break
                fi
            done
            if [[ ${found} == false ]]; then
                violations+=("Branch diff includes ${changed_path} but ### ${primary} table omits it")
            fi
        done <<< "${changed_files}"

        for dep in "${deferred_paths[@]}"; do
            [[ -z ${dep} ]] && continue
            norm="$(check_agent_report_normalize_path "${dep}" "${changed_files}")"
            while IFS= read -r changed_path; do
                [[ -z ${changed_path} ]] && continue
                changed_path="${changed_path#./}"
                if [[ ${changed_path} == "${norm}" ]]; then
                    violations+=("### ${deferred} lists ${norm} but branch diff still modifies it (revert or move to ### ${primary})")
                fi
            done <<< "${changed_files}"
        done
    fi

    if [[ ${#violations[@]} -gt 0 ]]; then
        printf '%s\n' "${violations[@]}"
        return 1
    fi
    return 0
}

#######################################
# check_agent_report_uses_path_changes_table: Return whether Changes table rows are file paths
#
# Globals:
#   None
#
# Arguments:
#   $1 - Report check mode (caller agent_report_check)
#
# Outputs:
#   None
#
# Returns:
#   0 when ### Changes first column is repository paths; 1 for commit-based tables
#
#######################################
function check_agent_report_uses_path_changes_table {
    [[ ${1:-} != "commits" ]]
}
