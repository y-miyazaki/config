<#
.SYNOPSIS
  Windows の高速化・省メモリ設定を適用するスクリプト（元に戻す機能付き）

.DESCRIPTION
  - 既定は DRY RUN（変更しない）。現在のメモリ使用状況と、変更予定の内容を表示する。
  - -Apply を付けたときだけ変更する。
  - 変更前の値を JSON にバックアップする。-Restore で元に戻せる。
  - 既に目標の状態になっている項目は何もしない（何度実行しても同じ結果になる）。
  - 影響が小さいものは Default、引き換えに失う機能があるものは Optional（-Include で指定）。

  サービスは「常に動いていて、止める理由が説明できるもの」だけを対象にしている。
  手動起動のサービスは使うときしか動かないため、無効化しても速くならない。

  次の項目は、不具合や性能低下につながるため意図的に対象外にしている。
    - SysMain（SuperFetch）  : アプリの起動が遅くなることがある
    - ページファイルの無効化 : メモリ不足でアプリが落ちる
    - Print Spooler / WLAN AutoConfig / Themes / Touch Keyboard : 印刷・無線・画面表示・入力が使えなくなる
    - VPN / スマートカード / ネットワーク探索 / Bluetooth 関連 : 接続やログインができなくなる
    - Windows Update / Defender / ブラウザの自動更新 : セキュリティが弱くなる

.EXAMPLE
  .\optimize_performance.ps1                               # 確認のみ
  .\optimize_performance.ps1 -Apply                        # 既定カテゴリを適用
  .\optimize_performance.ps1 -Apply -Include Search,Edge   # Optional も適用
  .\optimize_performance.ps1 -Apply -Exclude Telemetry     # カテゴリを除外
  .\optimize_performance.ps1 -Restore C:\path\ServiceBackup_xxx.json -Apply

.NOTES
  管理者権限の PowerShell で実行する（事前に復元ポイントの作成を推奨）。
  画面表示の設定（HKCU）は実行したユーザーに適用されるため、普段使うアカウントで実行すること。
  画面表示の設定は、サインアウトして入り直すと反映される。
  会社の PC では、管理ポリシーを確認してから実行すること。
#>
[CmdletBinding()]                                  # -Verbose などの共通パラメーターを使えるようにする
param(
    [switch]$Apply,                                # 指定したときだけ実際に変更する
    [string[]]$Include = @(),                      # 追加で適用する Optional カテゴリ
    [string[]]$Exclude = @(),                      # 適用しないカテゴリ
    [string]$Restore,                              # 復元に使うバックアップ JSON のパス
    [string]$BackupDir = $env:USERPROFILE          # バックアップの保存先（既定はユーザーフォルダー）
)

$ErrorActionPreference = 'Stop'                    # エラーを握りつぶさず、例外として扱う

# 現在のユーザーが管理者として実行しているかを調べる
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($Apply -and -not $isAdmin) { throw '管理者として実行してください。' }   # 変更には管理者権限が必要

# ============================================================================
# サービスの設定
# N: サービス名 / C: カテゴリ / O: $true は -Include 指定時のみ / T: 変更後の起動の種類 / D: 説明
# ============================================================================
$Services = @(
    # 利用状況データを Microsoft に送るサービス。常駐して CPU・ディスク・通信を使う。
    # 止めるとフィードバック Hub が使えない。会社で端末管理に利用している場合は -Exclude Telemetry
    @{ N='DiagTrack';  C='Telemetry'; O=$false; T='Disabled'; D='利用状況データの送信' }

    # オフライン地図を管理・更新するサービス。自動起動する。
    # 止めるとマップアプリのオフライン地図が使えない（オンラインの地図は使える）
    @{ N='MapsBroker'; C='Maps';      O=$false; T='Disabled'; D='オフライン地図の管理' }

    # ファイル検索の索引を作るサービス。索引作成中に CPU・ディスク・メモリを使う。
    # 止めるとスタートメニュー・エクスプローラー・Outlook の検索が遅くなるため Optional
    @{ N='WSearch';    C='Search';    O=$true;  T='Disabled'; D='Windows Search（検索が遅くなる）' }
)

# ============================================================================
# レジストリの設定
# P: キー / N: 値の名前 / V: 変更後の値 / K: 値の種類 / C: カテゴリ / O: Optional / D: 説明
# ============================================================================
$Registry = @(
    # 透明効果をやめる（既定: 1 = 有効）。画面描画の負荷が下がる
    @{ P='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
       N='EnableTransparency';   V=0;     K='DWord';  C='Visual'; O=$false; D='透明効果を無効化' }

    # ウィンドウの最小化・最大化アニメーションをやめる（既定: "1" = 有効）。体感速度が上がる
    @{ P='HKCU:\Control Panel\Desktop\WindowMetrics'
       N='MinAnimate';           V='0';   K='String'; C='Visual'; O=$false; D='ウィンドウのアニメーションを無効化' }

    # タスクバーのアニメーションをやめる（既定: 1 = 有効）
    @{ P='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
       N='TaskbarAnimations';    V=0;     K='DWord';  C='Visual'; O=$false; D='タスクバーのアニメーションを無効化' }

    # サブメニューが開くまでの待ち時間をミリ秒で指定する（既定: "400"）
    @{ P='HKCU:\Control Panel\Desktop'
       N='MenuShowDelay';        V='100'; K='String'; C='Visual'; O=$false; D='メニュー表示の待ち時間を短縮' }

    # ゲームの録画機能をやめる。裏で録画している場合の CPU・GPU・メモリ使用がなくなる。
    # 引き換えに Xbox Game Bar の録画は使えない
    @{ P='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
       N='AppCaptureEnabled';    V=0;     K='DWord';  C='GameDVR'; O=$false; D='ゲーム録画を無効化' }

    # 上の録画機能を、ゲーム側の設定でも無効にする（既定: 1 = 有効）
    @{ P='HKCU:\System\GameConfigStore'
       N='GameDVR_Enabled';      V=0;     K='DWord';  C='GameDVR'; O=$false; D='ゲーム録画を無効化' }

    # Edge の「スタートアップ ブースト」をやめる。サインイン時から Edge が常駐しなくなりメモリが空く。
    # Edge の起動は少し遅くなる。ポリシーで設定するため、Edge に「組織によって管理」と表示される
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Edge'
       N='StartupBoostEnabled';  V=0;     K='DWord';  C='Edge'; O=$true; D='Edge の事前起動を無効化' }

    # Edge を閉じた後も裏で動き続ける機能をやめる。Edge を閉じている間の通知は届かなくなる
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Edge'
       N='BackgroundModeEnabled'; V=0;    K='DWord';  C='Edge'; O=$true; D='Edge のバックグラウンド実行を無効化' }
)

# ============================================================================
# 関数
# ============================================================================

# サービスの現在の状態を返す。存在しないサービスは $null
function Get-ServiceState([string]$Name) {
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue           # サービスを検索
    if (-not $svc) { return $null }                                        # この PC にない
    # 「自動（遅延開始）」かどうかは、レジストリの DelayedAutostart で判定する
    $delayed = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -ErrorAction SilentlyContinue).DelayedAutostart -eq 1
    [pscustomobject]@{                                                     # バックアップに保存する形式
        Type = 'Service'; Name = $Name; StartType = "$($svc.StartType)"; Delayed = $delayed; Status = "$($svc.Status)"
    }
}

# サービスの起動の種類を変更する
function Set-StartMode([string]$Name, [string]$Type, [bool]$Delayed = $false) {
    if ($Type -eq 'Automatic' -and $Delayed) {                             # 遅延開始は Set-Service で指定できない
        & sc.exe config $Name start= delayed-auto | Out-Null               # sc.exe で設定する
        if ($LASTEXITCODE -ne 0) { throw "sc.exe が失敗しました ($LASTEXITCODE)" }   # 失敗を見逃さない
    } else {
        Set-Service -Name $Name -StartupType $Type                         # それ以外は標準の方法で設定
    }
}

# レジストリ値の現在の状態を返す
function Get-RegState([string]$Path, [string]$Name) {
    $key = if (Test-Path $Path) { Get-Item -Path $Path }                   # キーがあれば開く
    $exists = [bool]($key -and ($key.GetValueNames() -contains $Name))     # 値があるか
    [pscustomobject]@{                                                     # バックアップに保存する形式
        Type      = 'Registry'
        Path      = $Path
        Name      = $Name
        Exists    = $exists
        Value     = if ($exists) { $key.GetValue($Name, $null, 'DoNotExpandEnvironmentNames') }  # 現在の値
        ValueKind = if ($exists) { "$($key.GetValueKind($Name))" }         # 現在の値の種類
    }
}

# レジストリ値を書き込む
function Set-RegValue([string]$Path, [string]$Name, $Value, [string]$Kind) {
    # キーがないときだけ作る（既存のキーに New-Item -Force を使うと中の値が消える）
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Kind -Force | Out-Null   # 値を上書き
}

# バックアップ一覧をファイルに書き出す。途中で失敗しても戻せるように、変更のたびに呼ぶ
function Save-Backup($Items, [string]$Path) {
    ConvertTo-Json -InputObject @($Items) | Set-Content -Path $Path -Encoding UTF8   # 1 件でも配列で保存
}

# メモリの状況を表示する（読み取りのみ）
function Show-Status {
    $os = Get-CimInstance Win32_OperatingSystem                            # OS 情報（単位は KB）
    Write-Host ("メモリ: 合計 {0:N1} GB / 空き {1:N1} GB" -f ($os.TotalVisibleMemorySize / 1MB), ($os.FreePhysicalMemory / 1MB))
    Write-Host '--- メモリ使用量の上位 ---'
    Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 8 `
        Name, @{ n = 'MB'; e = { [int]($_.WorkingSet64 / 1MB) } } | Format-Table -AutoSize | Out-Host
    Write-Host '--- 自動起動アプリ（不要なものは「設定 > アプリ > スタートアップ」でオフにする） ---'
    Get-CimInstance Win32_StartupCommand | Select-Object Name, Location | Format-Table -AutoSize | Out-Host
}

# ============================================================================
# 復元モード（-Restore 指定時）
# ============================================================================
if ($Restore) {
    $items = Get-Content -Raw -Encoding UTF8 -Path $Restore | ConvertFrom-Json    # バックアップを読み込む
    $failed = $false                                                       # 失敗した項目があるか
    foreach ($i in $items) {
        try {
            if ($i.Type -eq 'Registry') {                                 # レジストリの項目
                $label = if ($i.Exists) { $i.Value } else { '(値を削除)' }  # 表示用の文字列
                Write-Host "[RESTORE] $($i.Path)\$($i.Name) -> $label"
                if (-not $Apply) { continue }                              # DRY RUN は表示のみ
                if ($i.Exists) {                                           # 元々あった値は書き戻す
                    Set-RegValue $i.Path $i.Name $i.Value $i.ValueKind
                } elseif ((Get-RegState $i.Path $i.Name).Exists) {         # 元々なかった値は削除する
                    Remove-ItemProperty -Path $i.Path -Name $i.Name
                }
            } else {                                                       # サービスの項目（旧版のバックアップも含む）
                if (-not (Get-Service -Name $i.Name -ErrorAction SilentlyContinue)) { continue }   # ないものは飛ばす
                Write-Host ("[RESTORE] {0} -> {1}{2}" -f $i.Name, $i.StartType, $(if ($i.Delayed) {' (Delayed)'}))
                if (-not $Apply) { continue }                              # DRY RUN は表示のみ
                Set-StartMode $i.Name $i.StartType $i.Delayed              # 起動の種類を戻す
                if ($i.Status -eq 'Running' -and $i.StartType -ne 'Disabled') {   # 元々動いていたら
                    Start-Service $i.Name -ErrorAction SilentlyContinue    # 起動し直す
                }
            }
        } catch { Write-Warning "$($i.Name): $($_.Exception.Message)"; $failed = $true }   # 失敗しても残りを続ける
    }
    if (-not $Apply) { Write-Host "`n(DRY RUN) 実際に戻すには -Apply を付けてください。" }
    if ($failed) { exit 1 }                                                # 失敗があれば異常終了にする
    return                                                                 # 復元モードはここで終了
}

# ============================================================================
# 適用モード
# ============================================================================
Show-Status                                                                # 変更前の状況を表示

# 除外されておらず、Default か -Include で指定されたカテゴリだけを対象にする
$selected = { ($_.C -notin $Exclude) -and ((-not $_.O) -or ($_.C -in $Include)) }

$backup = @()                                                              # 変更前の状態
$report = @()                                                              # 画面に出す結果
$path = Join-Path $BackupDir ("ServiceBackup_{0:yyyyMMdd_HHmmss}.json" -f (Get-Date))   # バックアップ先

# --- サービス ---
foreach ($t in ($Services | Where-Object $selected)) {
    $state = Get-ServiceState $t.N                                         # 現在の状態
    if (-not $state) { continue }                                          # この OS にないサービスは飛ばす
    if ($state.StartType -eq $t.T) { continue }                            # 設定済みなら何もしない
    $result = 'DRY RUN'
    if ($Apply) {
        $backup += $state                                                  # 変更前の状態を追加し
        Save-Backup $backup $path                                          # 変更する前に保存する
        try {
            Set-StartMode $t.N $t.T                                        # 次回から起動しないようにする
            $result = 'OK'
            if ($state.Status -eq 'Running') {                                # 今動いていれば停止する
                try { Stop-Service -Name $t.N -Force -ErrorAction Stop }       # 失敗を捕まえる
                catch { $result = 'OK（停止は失敗。再起動後に停止）' }           # 起動の種類は変更できている
            }
        } catch { $result = "FAIL: $($_.Exception.Message)" }              # 失敗理由を記録
    }
    $report += [pscustomobject]@{ Item = $t.N; Category = $t.C; From = $state.StartType; To = $t.T; Result = $result; Note = $t.D }
}

# --- レジストリ ---
foreach ($t in ($Registry | Where-Object $selected)) {
    $result = 'DRY RUN'
    try {
        $state = Get-RegState $t.P $t.N                                    # 現在の値
        if ($state.Exists -and "$($state.Value)" -eq "$($t.V)" -and $state.ValueKind -eq $t.K) { continue }   # 設定済み
        if ($Apply) {
            $backup += $state                                              # 変更前の値を追加し
            Save-Backup $backup $path                                      # 変更する前に保存する
            Set-RegValue $t.P $t.N $t.V $t.K                               # 値を書き込む
            $result = 'OK'
        }
    } catch { $result = "FAIL: $($_.Exception.Message)" }                  # 失敗理由を記録
    $from = if ($state.Exists) { $state.Value } else { '(未設定)' }         # 表示用の変更前の値
    $report += [pscustomobject]@{ Item = $t.N; Category = $t.C; From = $from; To = $t.V; Result = $result; Note = $t.D }
}

$report | Format-Table -AutoSize -Wrap | Out-Host                          # 結果の一覧を表示

if ($report.Count -eq 0) {                                                 # 全項目が設定済み
    Write-Host '変更対象はありませんでした。'
} elseif (-not $Apply) {                                                   # DRY RUN
    Write-Host "(DRY RUN) 変更なし。適用するには -Apply を付けてください。対象: $($report.Count) 件"
} else {                                                                   # 適用した
    Write-Host "バックアップ: $path`n元に戻す: .\optimize_performance.ps1 -Restore `"$path`" -Apply"
    if ($report.Result -like 'FAIL*') { exit 1 }                           # 失敗があれば異常終了にする
}
