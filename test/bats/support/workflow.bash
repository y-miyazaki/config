#!/bin/bash
# Helpers for testing the inline shell of .github/workflows/*.yaml.

#######################################
# workflow_run_block: Print the shell of one step's `run: |` block, without its YAML indentation
#
# Globals:
#   None
#
# Arguments:
#   $1 - Workflow file path
#   $2 - Step name (the exact value of `- name:`; the first match is used)
#
# Outputs:
#   STDOUT: the run block
#
# Returns:
#   0 when the block was found, 1 otherwise
#
#######################################
workflow_run_block() {
    awk -v want="- name: $2" '
        { line = $0; sub(/^ +/, "", line); indent = length($0) - length(line) }
        in_run {
            if (line != "" && indent <= run_indent) exit
            if (!body_indent && line != "") body_indent = indent
            print substr($0, body_indent + 1)
            found = 1
            next
        }
        in_step && line ~ /^- name: / { exit }
        line == want { in_step = 1; next }
        in_step && line == "run: |" { in_run = 1; run_indent = indent }
        END { exit !found }
    ' "$1"
}
