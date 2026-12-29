#!/usr/bin/env bats
# shellcheck disable=SC2016,SC2030,SC2031,SC2034,SC2154

# Tests for scripts/self/os/windows/optimize_performance.ps1
#
# Use cases:
# - the file starts with a UTF-8 BOM so Windows PowerShell 5.1 reads the Japanese text
# - only the reviewed services are targeted
# - dry run changes nothing, apply is idempotent, and restore returns the original values
#   (needs pwsh; skipped without it)
# - a service that cannot be stopped is not reported as plain OK (needs pwsh)

_bats_support="$(dirname "${BATS_TEST_FILENAME}")"
while [[ ! -f "${_bats_support}/support/common.bash" ]]; do
    _bats_support="$(dirname "${_bats_support}")"
done
# shellcheck disable=SC1091
source "${_bats_support}/support/common.bash"

setup() {
    SCRIPT="$(bats_workspace_root)/scripts/self/os/windows/optimize_performance.ps1"
}

# Copy of the script with the Windows-only parts replaced by fakes that keep state in $DB
prepare_pwsh_copy() {
    PWSH="${PWSH_BIN:-$(command -v pwsh || true)}"
    [[ -n ${PWSH} ]] || skip "pwsh is not installed"
    export DB="${BATS_TEST_TMPDIR}/db.json"
    cat > "${DB}" << 'EOF'
{"svc":{"DiagTrack":"Automatic","MapsBroker":"Automatic","WSearch":"Automatic"},
 "reg":{"HKCU:\\Control Panel\\Desktop|MenuShowDelay":{"v":"400","k":"String"}}}
EOF
    cat > "${BATS_TEST_TMPDIR}/mock.ps1" << 'EOF'
$db = Get-Content -Raw $env:DB | ConvertFrom-Json -AsHashtable
function Save-Db { $db | ConvertTo-Json -Depth 5 | Set-Content $env:DB }
function Show-Status {}
function Get-Service { param($Name, $ErrorAction) if ($db.svc.ContainsKey($Name)) { [pscustomobject]@{ StartType = $db.svc[$Name]; Status = 'Running' } } }
function Set-Service { param($Name, $StartupType) $db.svc[$Name] = $StartupType; Save-Db }
function Stop-Service { param($Name, [switch]$Force, $ErrorAction) if ($env:STOP_FAILS) { throw 'denied' } }
function Start-Service { param($Name, $ErrorAction) }
function Get-ItemProperty { param($Path, $ErrorAction) [pscustomobject]@{ DelayedAutostart = 0 } }
function Get-RegState($Path, $Name) { $k = "$Path|$Name"; $e = $db.reg.ContainsKey($k)
  [pscustomobject]@{ Type='Registry'; Path=$Path; Name=$Name; Exists=$e; Value= if($e){$db.reg[$k].v}; ValueKind= if($e){$db.reg[$k].k} } }
function Set-RegValue($Path, $Name, $Value, $Kind) { $db.reg["$Path|$Name"] = @{ v=$Value; k=$Kind }; Save-Db }
function Remove-ItemProperty { param($Path, $Name) $db.reg.Remove("$Path|$Name"); Save-Db }
EOF
    COPY="${BATS_TEST_TMPDIR}/copy.ps1"
    awk -v mock="${BATS_TEST_TMPDIR}/mock.ps1" '
        /^\$isAdmin = \(/ { print "$isAdmin = $true"; skip = 1; next }
        skip && /^if \(\$Apply/ { skip = 0 }
        skip { next }
        /^if \(\$Restore\)/ && !done { print ". " mock; done = 1 }
        { print }
    ' "${SCRIPT}" > "${COPY}"
}

run_copy() {
    "${PWSH}" -NoProfile -File "${COPY}" -BackupDir "${BATS_TEST_TMPDIR}" "$@"
}

# Compare parsed JSON so that formatting differences do not matter
same_state() {
    "${PWSH}" -NoProfile -Command "
        function n(\$p) { \$h = Get-Content -Raw \$p | ConvertFrom-Json -AsHashtable
            (\$h.svc.Keys | Sort-Object | ForEach-Object { \"\$_=\$(\$h.svc[\$_])\" }) +
            (\$h.reg.Keys | Sort-Object | ForEach-Object { \"\$_=\$(\$h.reg[\$_].v)\" }) -join ';' }
        if ((n '$1') -ne (n '$2')) { exit 1 }"
}

@test "apply is idempotent and restore returns the original values" {
    prepare_pwsh_copy
    cp "${DB}" "${BATS_TEST_TMPDIR}/original.json"
    run run_copy
    [ "$status" -eq 0 ]
    same_state "${BATS_TEST_TMPDIR}/original.json" "${DB}"
    run run_copy -Apply
    [ "$status" -eq 0 ]
    run run_copy -Apply
    [[ $output == *"変更対象はありませんでした"* ]]
    [ "$(find "${BATS_TEST_TMPDIR}" -name 'ServiceBackup_*.json' | wc -l)" -eq 1 ]
    run run_copy -Restore "$(find "${BATS_TEST_TMPDIR}" -name 'ServiceBackup_*.json')" -Apply
    [ "$status" -eq 0 ]
    same_state "${BATS_TEST_TMPDIR}/original.json" "${DB}"
}

@test "apply reports a service that cannot be stopped" {
    prepare_pwsh_copy
    STOP_FAILS=1 run run_copy -Apply
    [ "$status" -eq 0 ]
    [[ $output == *"停止は失敗"* ]]
}

@test "file starts with a UTF-8 byte order mark" {
    [ "$(head -c 3 "${SCRIPT}" | od -An -tx1 | tr -d ' \n')" = "efbbbf" ]
}

@test "only the reviewed services are targeted" {
    run bash -c "grep -o \"N='[A-Za-z]*';  *C='[A-Za-z]*'\" '${SCRIPT}' | grep -E \"C='(Telemetry|Maps|Search)'\" | cut -d\"'\" -f2 | tr '\n' ' '"
    [ "$output" = "DiagTrack MapsBroker WSearch " ]
    run grep -qE "N='(RasMan|SCardSvr|TermService|Netlogon|seclogon|wuauserv|WinDefend|Spooler)'" "${SCRIPT}"
    [ "$status" -ne 0 ]
}
