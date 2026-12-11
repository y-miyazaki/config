#!/bin/bash
#######################################
# Description:
#   Isolated measurement of context-mode (mksglu/context-mode): install the npm package into a
#   temporary directory, start its MCP server with a temporary HOME, and compare the bytes that
#   reach the agent with and without context-mode for the same commands. Also checks that the
#   full output stays searchable (ctx_search) and how the PreToolUse hook treats a large Read.
#
# Usage:
#   bash scripts/self/token/measure_context_mode.sh [--version <x.y.z>] [--package-dir <dir>] [--repo <dir>]
#
# Design Rules:
#   - Repository-only script; nothing is installed globally and no plugin or hook is registered
#   - The package is installed with npm install --prefix <tmp> --ignore-scripts; --package-dir skips
#     npm and uses an extracted package (the directory that holds server.mjs and hook.mjs)
#   - HOME and TMPDIR of the context-mode processes (npm, server, hook) point at a temporary directory;
#     CLAUDE_PROJECT_DIR points at the repo
#   - Isolation is checked, not assumed: the script fingerprints ~/.claude/settings.json, ~/.context-mode,
#     the repository's tracked diff, untracked file contents and ignored-path list before and after,
#     and exits 1 on any difference (anything inside an ignored path that already exists is not seen)
#   - Only read-only commands run in the repository (git status/diff/log, ls, find, grep)
#   - bytes are measured on the text the MCP tool returns; tokens are estimated as bytes / 4
#   - No result is written into the repository
#
# Output:
#   Markdown on stdout: a case table, a recall check, a hook check and an isolation verdict
#
# Dependencies:
#   - bash, git, node (>= 24.15), python3, npm (unless --package-dir)
#
# Environment:
#   CONTEXT_MODE_VERSION   Package version (default 2.2.12)
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

PACKAGE_VERSION="${CONTEXT_MODE_VERSION:-2.2.12}"
PACKAGE_DIR=""
REPO_DIR=""
WORK_DIR=""
REAL_HOME="${HOME}"

#######################################
# show_usage: Print usage and exit 0
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Usage text on stdout
#
# Returns:
#   Exits 0
#
#######################################
function show_usage {
    cat << EOF
Usage: $(basename "$0") [--version <x.y.z>] [--package-dir <dir>] [--repo <dir>]

Measure context-mode in isolation (temporary HOME, no global install, no plugin registration).

Options:
  -h, --help             Display this help message
  --version <x.y.z>      context-mode version to install (default: \$CONTEXT_MODE_VERSION or 2.2.12)
  --package-dir <dir>    Use an extracted package (holds server.mjs and hook.mjs); skips npm
  --repo <dir>           Repository to run the read-only commands in (default: git root of the current directory)

Examples:
  bash scripts/self/token/measure_context_mode.sh
  bash scripts/self/token/measure_context_mode.sh --version 2.2.12 --repo .
EOF
    exit 0
}

#######################################
# parse_arguments: Parse CLI options
#
# Globals:
#   PACKAGE_VERSION, PACKAGE_DIR, REPO_DIR
#
# Arguments:
#   $@ - CLI arguments
#
# Outputs:
#   Errors on stderr
#
# Returns:
#   0 on success; exits 1 on an unknown option or a missing value
#
#######################################
function parse_arguments {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h | --help)
                show_usage
                ;;
            --version | --package-dir | --repo)
                if [[ $# -lt 2 || -z $2 ]]; then
                    echo "Option $1 requires a value" >&2
                    exit 1
                fi
                case "$1" in
                    --version) PACKAGE_VERSION="$2" ;;
                    --package-dir) PACKAGE_DIR="$2" ;;
                    --repo) REPO_DIR="$2" ;;
                esac
                shift 2
                ;;
            *)
                echo "Unknown option: $1" >&2
                exit 1
                ;;
        esac
    done
}

#######################################
# cleanup: Remove the temporary work directory
#
# Globals:
#   WORK_DIR
#
# Arguments:
#   None
#
# Outputs:
#   None
#
# Returns:
#   0
#
#######################################
function cleanup {
    if [[ -n ${WORK_DIR} && -d ${WORK_DIR} ]]; then
        rm -rf "${WORK_DIR}"
    fi
}

#######################################
# fingerprint_state: Print a fingerprint of everything the measurement must not change
#
# Globals:
#   REAL_HOME, REPO_DIR
#
# Arguments:
#   None
#
# Outputs:
#   One sha256 line on stdout
#
# Returns:
#   0 on success; non-zero when git fails in the repository
#
#######################################
function fingerprint_state {
    {
        if [[ -f "${REAL_HOME}/.claude/settings.json" ]]; then
            sha256sum "${REAL_HOME}/.claude/settings.json"
        fi
        if [[ -e "${REAL_HOME}/.context-mode" ]]; then
            find "${REAL_HOME}/.context-mode" -printf '%p %s %T@\n' | sort
        fi
        git -C "${REPO_DIR}" status --porcelain --ignored
        git -C "${REPO_DIR}" diff --cached --binary
        git -C "${REPO_DIR}" diff --binary
        (
            cd "${REPO_DIR}"
            while IFS= read -r -d '' path; do
                if [[ -f ${path} ]]; then
                    sha256sum -- "${path}"
                fi
            done < <(git ls-files -o --exclude-standard -z)
        )
    } | sha256sum | cut -d' ' -f1
}

#######################################
# install_package: Install the npm package into the work directory without running scripts
#
# Globals:
#   PACKAGE_VERSION, PACKAGE_DIR, WORK_DIR
#
# Arguments:
#   None
#
# Outputs:
#   Sets PACKAGE_DIR; npm output on stderr
#
# Returns:
#   0 on success; exits 1 when npm fails or the package has no server.mjs
#
#######################################
function install_package {
    if [[ -d ${PACKAGE_DIR} ]]; then
        PACKAGE_DIR="$(cd "${PACKAGE_DIR}" && pwd)"
    fi
    if [[ -z ${PACKAGE_DIR} ]]; then
        mkdir -p "${WORK_DIR}/tmp"
        if ! HOME="${WORK_DIR}/home" TMPDIR="${WORK_DIR}/tmp" npm install --prefix "${WORK_DIR}/npm" --ignore-scripts --no-audit --no-fund \
            "context-mode@${PACKAGE_VERSION}" >&2; then
            echo "measure_context_mode: npm install context-mode@${PACKAGE_VERSION} failed" >&2
            exit 1
        fi
        PACKAGE_DIR="${WORK_DIR}/npm/node_modules/context-mode"
    fi
    if [[ ! -f "${PACKAGE_DIR}/server.mjs" || ! -f "${PACKAGE_DIR}/hook.mjs" ]]; then
        echo "measure_context_mode: ${PACKAGE_DIR} has no server.mjs / hook.mjs" >&2
        exit 1
    fi
}

#######################################
# require_node_version: Check that node is at least 24.15 (the package's engines field)
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Errors on stderr
#
# Returns:
#   0 when node is new enough; exits 1 otherwise
#
#######################################
function require_node_version {
    local version major minor
    version="$(node --version)"
    version="${version#v}"
    major="${version%%.*}"
    minor="${version#*.}"
    minor="${minor%%.*}"
    if ((major < 24 || (major == 24 && minor < 15))); then
        echo "measure_context_mode: node >= 24.15 is required (found ${version})" >&2
        exit 1
    fi
}

#######################################
# run_driver: Drive the MCP server and the hook, and print the report
#
# Globals:
#   PACKAGE_DIR, REPO_DIR, WORK_DIR
#
# Arguments:
#   None
#
# Outputs:
#   Markdown report on stdout
#
# Returns:
#   0 on success; non-zero when the server or hook misbehaves
#
#######################################
function run_driver {
    python3 -I - "${PACKAGE_DIR}" "${REPO_DIR}" "${WORK_DIR}" << 'PY'
import json
import os
import shlex
import subprocess
import sys

package, repo, work = sys.argv[1:4]
home = os.path.join(work, "home")
tmp = os.path.join(work, "tmp")
os.makedirs(home, exist_ok=True)
os.makedirs(tmp, exist_ok=True)
env = dict(os.environ, HOME=home, TMPDIR=tmp, CLAUDE_PROJECT_DIR=repo)

fixture = os.path.join(work, "big.log")
with open(fixture, "w", encoding="utf-8") as f:
    for i in range(2000):
        mark = "SENTINEL-7777 " if i == 1500 else ""
        f.write(f"line {i} {mark}{'x' * 60}\n")

seq = [0]


def rpc(server, method, params=None):
    seq[0] += 1
    msg = {"jsonrpc": "2.0", "id": seq[0], "method": method, "params": params or {}}
    server.stdin.write(json.dumps(msg) + "\n")
    server.stdin.flush()
    while True:
        line = server.stdout.readline()
        if not line:
            raise SystemExit("measure_context_mode: MCP server closed the pipe")
        try:
            reply = json.loads(line)
        except ValueError:
            raise SystemExit(f"measure_context_mode: MCP server wrote non-JSON to stdout: {line[:200]!r}")
        if isinstance(reply, dict) and reply.get("id") == seq[0]:
            return reply


def call(server, name, arguments):
    reply = rpc(server, "tools/call", {"name": name, "arguments": arguments})
    result = reply.get("result", {})
    text = "".join(c.get("text", "") for c in result.get("content", []))
    # ctx_execute marks a command that exits non-zero with isError and an "exit N" first line;
    # that is the command's own result. Any other error reply is a tool failure.
    if "error" in reply or (result.get("isError") and not text.startswith("exit ")):
        raise SystemExit(f"measure_context_mode: {name} failed: {json.dumps(reply)[:300]}")
    return text


def sh(cmd):
    return subprocess.run(cmd, shell=True, cwd=repo, env=env, capture_output=True, text=True).stdout


def hook_log_size():
    path = os.path.join(home, ".context-mode", "hook-errors.log")
    return os.path.getsize(path) if os.path.exists(path) else 0


def hook(tool_input):
    log_before = hook_log_size()
    event = {"hook_event_name": "PreToolUse", "tool_name": "Read", "tool_input": tool_input,
             "cwd": repo, "session_id": "measure"}
    out = subprocess.run(["node", os.path.join(package, "hook.mjs"), "--agent", "claude-code"],
                         input=json.dumps(event), capture_output=True, text=True, env=env, cwd=repo)
    if out.returncode != 0 or hook_log_size() > log_before:
        return "error"
    if not out.stdout.strip():
        return "allow"
    try:
        payload = json.loads(out.stdout)
    except ValueError:
        return "error"
    if not isinstance(payload, dict):
        return "error"
    specific = payload.get("hookSpecificOutput", {})
    if not isinstance(specific, dict):
        return "error"
    decision = specific.get("permissionDecision", "allow")
    return "deny" if decision == "deny" else "allow"


def run(server):
    rpc(server, "initialize", {"protocolVersion": "2024-11-05", "capabilities": {},
                               "clientInfo": {"name": "measure_context_mode", "version": "0"}})
    server.stdin.write('{"jsonrpc":"2.0","method":"notifications/initialized"}\n')
    server.stdin.flush()

    cases = [
        ("git status", "git status"),
        ("git diff HEAD~3", "git diff HEAD~3"),
        ("git log -n 30", "git log -n 30"),
        ("ls -la", "ls -la"),
        ("find scripts -type f", "find scripts -type f"),
        ("grep -rn", "grep -rn 'set -euo' scripts"),
        ("git log -p -n 5", "git log -p -n 5"),
        ("synthetic 2000-line log", f"cat {shlex.quote(fixture)}"),
    ]
    print("## Output bytes reaching the agent (tokens = bytes / 4)\n")
    print("| case | raw bytes | context-mode (no intent) | context-mode (intent) | saved (intent) |")
    print("| --- | ---: | ---: | ---: | ---: |")
    for name, cmd in cases:
        raw = len(sh(cmd).encode())
        plain = len(call(server, "ctx_execute", {"language": "shell", "code": cmd}).encode())
        intent = len(call(server, "ctx_execute", {"language": "shell", "code": cmd,
                                                  "intent": "find what changed or matters"}).encode())
        saved = f"{(1 - intent / raw) * 100:.0f}%" if raw else "-"
        print(f"| {name} | {raw} | {plain} | {intent} | {saved} |")

    reply = call(server, "ctx_search", {"queries": ["SENTINEL-7777"]})
    found = "line 1500 SENTINEL-7777" in reply
    print(f"\n## Recall\n\nctx_search finds a line from the middle of the synthetic output: {'PASS' if found else 'FAIL'}")

    print("\n## PreToolUse hook (Read)\n")
    print(f"- full Read of a {os.path.getsize(fixture)}-byte file: {hook({'file_path': fixture})}")
    print(f"- Read with offset and limit: {hook({'file_path': fixture, 'offset': 1, 'limit': 50})}")
    return 0 if found else 1


proc = subprocess.Popen(
    ["node", os.path.join(package, "server.mjs")],
    cwd=repo, env=env, text=True,
    stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
)
try:
    code = run(proc)
finally:
    proc.stdin.close()
    proc.terminate()
    try:
        proc.wait(timeout=10)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
sys.exit(code)
PY
}

#######################################
# main: Run the isolated measurement and the isolation proof
#
# Globals:
#   REPO_DIR, WORK_DIR
#
# Arguments:
#   $@ - CLI arguments
#
# Outputs:
#   Report on stdout; errors on stderr
#
# Returns:
#   0 when the measurement ran and left the environment unchanged; exits 1 otherwise
#
#######################################
function main {
    local before after status=0

    parse_arguments "$@"
    command -v git > /dev/null 2>&1 || {
        echo "measure_context_mode: git is required" >&2
        exit 1
    }
    command -v node > /dev/null 2>&1 || {
        echo "measure_context_mode: node is required" >&2
        exit 1
    }
    command -v python3 > /dev/null 2>&1 || {
        echo "measure_context_mode: python3 is required" >&2
        exit 1
    }
    if [[ -z ${PACKAGE_DIR} ]]; then
        command -v npm > /dev/null 2>&1 || {
            echo "measure_context_mode: npm is required" >&2
            exit 1
        }
    fi
    require_node_version

    if [[ -z ${REPO_DIR} ]]; then
        REPO_DIR="$(git rev-parse --show-toplevel)"
    fi
    if [[ ! -d ${REPO_DIR} ]]; then
        echo "measure_context_mode: repository not found: ${REPO_DIR}" >&2
        exit 1
    fi
    REPO_DIR="$(cd "${REPO_DIR}" && pwd)"
    if ! git -C "${REPO_DIR}" rev-parse --git-dir > /dev/null 2>&1; then
        echo "measure_context_mode: not a git repository: ${REPO_DIR}" >&2
        exit 1
    fi

    WORK_DIR="$(mktemp -d)"
    trap cleanup EXIT
    mkdir -p "${WORK_DIR}/home"

    before="$(fingerprint_state)"
    install_package
    echo "# context-mode isolated measurement (version ${PACKAGE_VERSION})"
    echo
    run_driver || status=$?
    after="$(fingerprint_state)"

    echo
    echo "## Isolation"
    echo
    if [[ ${before} == "${after}" ]]; then
        echo "- ~/.claude/settings.json, ~/.context-mode and the repository state unchanged: PASS"
    else
        echo "- ~/.claude/settings.json, ~/.context-mode or the repository state changed: FAIL"
        status=1
    fi
    exit "${status}"
}

if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
    main "$@"
fi
