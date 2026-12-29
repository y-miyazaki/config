#!/bin/bash
#######################################
# Description:
#   Mac のキーボード、Finder、Dock などを決まった設定にそろえるスクリプト。
#
# Usage:
#   bash setup_settings.sh [check|apply|restore|apps]
#
# Design Rules:
#   - 何度実行しても同じ状態になる(冪等)。違う項目だけを書き込む。
#   - 新しい Mac でも動くように、macOS 標準の /bin/bash (3.2) で動く書き方にする。scripts/lib は使わず、共通処理は lib/settings_backup.sh に置く。
#   - 高速化の設定は、同じフォルダの optimize_performance.sh が持つ。
#   - 個人の設定ファイル(.zshrc など)は、秘密の情報が入りうるので扱わない。
#   - 導入するアプリの一覧は利用者ごとに違うため、リポジトリに置かず BREWFILE で指定する。
#
# Output:
#   apply は変更前の値を ${XDG_STATE_HOME:-~/.local/state}/mac_setup/backup.tsv に保存する。
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

# Homebrew を入れた直後は PATH が通っていないことがあるため、末尾に追加する
PATH="${PATH}:/opt/homebrew/bin:/usr/local/bin"

# Script directory and shared functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/self/os/mac/lib/settings_backup.sh
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/lib/settings_backup.sh"

# Global variables
# Dock と Finder を再起動した後の案内
UI_NOTE="キーボードと日本語入力の設定は、ログアウトして入り直すと反映されます。"
# Cursor のキー割り当てファイルを今回作ったら true
CURSOR_CREATED=false
# apps で使う Brewfile(導入するアプリの一覧)
BREWFILE="${BREWFILE:-${HOME}/.config/mac_setup/Brewfile}"
COMMAND=check
# apply で変更する前の値(名前を変える前のバックアップも戻せるように、フォルダ名は変えない)
BACKUP_FILE="${XDG_STATE_HOME:-${HOME}/.local/state}/mac_setup/backup.tsv"
# Cursor のキー割り当てファイル
CURSOR_KEYBINDINGS="${HOME}/Library/Application Support/Cursor/User/keybindings.json"

# 書式は "domain key type value"。「初期値」は macOS の標準の状態
SETTINGS=(
    # ---- キーボード ----
    # F1〜F12 を標準のファンクションキーとして使う(初期値: 輝度や音量の操作。fn 併用で切り替わる)
    "NSGlobalDomain com.apple.keyboard.fnState bool true"

    # 英字入力の文頭を自動で大文字にしない(初期値: する)
    "NSGlobalDomain NSAutomaticCapitalizationEnabled bool false"

    # 英単語のスペルを自動で修正しない(初期値: する)
    "NSGlobalDomain NSAutomaticSpellingCorrectionEnabled bool false"

    # Web の入力欄でもスペルを自動で修正しない(初期値: する)
    "NSGlobalDomain WebAutomaticSpellingCorrectionEnabled bool false"

    # スペースバーを2回押してもピリオドを自動入力しない(初期値: 入力する)
    "NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled bool false"

    # キーを押し続けたときの繰り返し間隔。単位は 15ms で、2 は約 30ms(システム設定で選べる最速)
    "NSGlobalDomain KeyRepeat int 2"

    # 繰り返しが始まるまでの時間。単位は 15ms で、15 は約 0.2 秒(システム設定で選べる最短)
    "NSGlobalDomain InitialKeyRepeat int 15"

    # ---- 日本語入力 ----
    # ライブ変換をやめ、スペースキーを押して変換する(初期値: ライブ変換する)
    "com.apple.inputmethod.Kotoeri JIMPrefLiveConversionKey bool false"

    # 打ち間違いを自動で修正しない(初期値: する)
    "com.apple.inputmethod.Kotoeri JIMPrefAutocorrectionKey bool false"

    # Windows 風のキー操作にする(初期値: しない)
    "com.apple.inputmethod.Kotoeri JIMPrefWindowsModeKey bool true"

    # ---- ファイル操作 ----
    # すべてのファイルの拡張子を表示する(初期値: 隠すものがある)
    "NSGlobalDomain AppleShowAllExtensions bool true"

    # 保存ダイアログを最初から広げた状態にする(初期値: 折りたたみ)
    "NSGlobalDomain NSNavPanelExpandedStateForSaveMode bool true"

    # 同上。アプリによって参照するキーが違うため、両方を設定する
    "NSGlobalDomain NSNavPanelExpandedStateForSaveMode2 bool true"

    # ---- Dock ----
    # 最近使ったアプリを Dock に表示しない(初期値: 表示する)
    "com.apple.dock show-recents bool false"

    # 起動中のアプリの下の点を表示しない(初期値: 表示する)
    "com.apple.dock show-process-indicators bool false"

    # ---- Finder ----
    # 新しいウィンドウをリスト表示にする(初期値: アイコン表示 icnv)
    "com.apple.finder FXPreferredViewStyle string Nlsv"

    # ウィンドウの下部に、現在の場所(パスバー)を表示する(初期値: 表示しない)
    "com.apple.finder ShowPathbar bool true"

    # 名前順に並べるとき、フォルダを先頭にまとめる(初期値: ファイルと混在)
    "com.apple.finder _FXSortFoldersFirst bool true"

    # 隠しファイル(.env や .github など)を表示する(初期値: 表示しない)
    "com.apple.finder AppleShowAllFiles bool true"

    # ゴミ箱の中身を 30 日後に自動で削除する(初期値: 削除しない)
    "com.apple.finder FXRemoveOldTrashItems bool true"
)

#######################################
# show_usage: Print usage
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
#   0
#######################################
function show_usage {
    cat << 'EOF'
Usage: setup_settings.sh [check|apply|restore|apps]

Commands:
  check     現在の値と目標の値を比較する(省略時。何も変更しない)
  apply     違う項目だけを設定する(変更前の値を保存)
  restore   apply で変更した設定を元に戻す
  apps      Brewfile に書いた、足りないアプリとコマンドを Homebrew で入れる

Options:
  -h, --help  この説明を表示する

Examples:
  setup_settings.sh apps
  setup_settings.sh apply
EOF
}

#######################################
# parse_arguments: Set the command
#
# Globals:
#   COMMAND - written
#
# Arguments:
#   $@ - command line arguments
#
# Outputs:
#   Error and usage on stderr for invalid input
#
# Returns:
#   0; exits 0 for --help and 1 for invalid input
#######################################
function parse_arguments {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            check | apply | restore | apps) COMMAND=$1 ;;
            -h | --help)
                show_usage
                exit 0
                ;;
            *)
                echo "不明な引数です: $1" >&2
                show_usage >&2
                exit 1
                ;;
        esac
        shift
    done
}

#######################################
# apply_settings: Write the settings that differ and create the Cursor keybindings
#
# Globals:
#   SETTINGS, BACKUP_FILE - read
#
# Arguments:
#   None
#
# Outputs:
#   One line per change
#
# Returns:
#   0 on success, 1 when a step failed
#######################################
function apply_settings {
    local entry domain key type value changed=0 failed=0
    mkdir -p "$(dirname "$BACKUP_FILE")"
    for entry in "${SETTINGS[@]}"; do
        read -r domain key type value <<< "$entry"
        # 設定済みなら何もしない
        [[ "$(defaults read "$domain" "$key" 2> /dev/null)" == "$(normalize_value "$value")" ]] && continue
        # 変更前の値を保存できて、書き込めた場合だけ成功
        if backup_setting "$domain" "$key" && defaults write "$domain" "$key" "-$type" "$value"; then
            echo "適用: $domain $key = $value"
            changed=1
        else
            echo "失敗: $domain $key" >&2
            failed=1
        fi
    done
    setup_cursor_keybindings || failed=1
    if ((changed)); then
        restart_ui "${UI_NOTE}"
    elif [[ ${CURSOR_CREATED} == false ]]; then
        echo "変更対象はありませんでした。"
    fi
    return "$failed"
}

#######################################
# compare_settings: Show which values differ from the target
#
# Globals:
#   SETTINGS, CURSOR_KEYBINDINGS - read
#
# Arguments:
#   None
#
# Outputs:
#   One line per setting and the count
#
# Returns:
#   0
#######################################
function compare_settings {
    local entry domain key type value current diff=0
    for entry in "${SETTINGS[@]}"; do
        read -r domain key type value <<< "$entry"
        current=$(defaults read "$domain" "$key" 2> /dev/null) || current="(未設定)"
        if [[ $current == "$(normalize_value "$value")" ]]; then
            echo "一致  $domain $key"
        else
            echo "相違  $domain $key: 現在 $current / 目標 $value"
            diff=$((diff + 1))
        fi
    done
    if grep -q '"shift+enter"' "$CURSOR_KEYBINDINGS" 2> /dev/null; then
        echo "一致  Cursor の Shift+Enter"
    else
        echo "相違  Cursor の Shift+Enter: 未設定"
        diff=$((diff + 1))
    fi
    echo "相違: $diff 件"
}

#######################################
# install_apps: Install what BREWFILE lists and is not installed yet
#
# Globals:
#   BREWFILE - read
#
# Arguments:
#   None
#
# Outputs:
#   Homebrew output, or the reason for failing on stderr
#
# Returns:
#   0 on success, 1 without Homebrew or BREWFILE, or when an install failed
#######################################
function install_apps {
    if ! command -v brew > /dev/null 2>&1; then
        echo "先に Homebrew を入れてください: https://brew.sh" >&2
        return 1
    fi
    if [[ ! -f ${BREWFILE} ]]; then
        echo "Brewfile がありません: ${BREWFILE}" >&2
        return 1
    fi
    # umask 027 のままだと入れたファイルを他ユーザーが読めないので戻す。導入済みのものは更新しない
    (umask 022 && brew bundle install --no-upgrade --file="${BREWFILE}")
}

#######################################
# require_environment: Stop unless this is macOS with the required commands
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Reason on stderr
#
# Returns:
#   0; exits 1 when the environment does not fit
#######################################
function require_environment {
    local name
    if [[ $(uname) != Darwin ]]; then
        echo "macOS 専用です。" >&2
        exit 1
    fi
    for name in defaults killall; do
        if ! command -v "${name}" > /dev/null 2>&1; then
            echo "必要なコマンドがありません: ${name}" >&2
            exit 1
        fi
    done
}

#######################################
# restore_settings: Put back the values saved by apply
#
# Globals:
#   BACKUP_FILE - read, then removed
#
# Arguments:
#   None
#
# Outputs:
#   Result on stdout
#
# Returns:
#   0 on success or without a backup, 1 when a value could not be restored
#######################################
function restore_settings {
    restore_backup "${UI_NOTE}"
}

#######################################
# setup_cursor_keybindings: Create the Cursor keybindings file if it does not exist
#
# Globals:
#   CURSOR_KEYBINDINGS - read
#   CURSOR_CREATED - set to true when the file is created
#
# Arguments:
#   None
#
# Outputs:
#   Created path
#
# Returns:
#   0 on success, 1 when it cannot be written
#######################################
# Shift+Enter でターミナルに改行(ESC + CR)を送る。既存のファイルは上書きしない(restore の対象外)
function setup_cursor_keybindings {
    if [[ -e $CURSOR_KEYBINDINGS ]]; then
        if ! grep -q '"shift+enter"' "$CURSOR_KEYBINDINGS"; then
            echo "手動で追記してください(既存のため変更しません): $CURSOR_KEYBINDINGS の shift+enter"
        fi
        return 0
    fi
    mkdir -p "$(dirname "$CURSOR_KEYBINDINGS")" || return 1
    cat > "$CURSOR_KEYBINDINGS" << 'JSON' || return 1
[
    {
        "key": "shift+enter",
        "command": "workbench.action.terminal.sendSequence",
        "args": {
            "text": "\u001b\r"
        },
        "when": "terminalFocus"
    }
]
JSON
    echo "作成: $CURSOR_KEYBINDINGS"
    CURSOR_CREATED=true
}

#######################################
# main: Run the selected command
#
# Globals:
#   COMMAND - read
#
# Arguments:
#   $@ - command line arguments
#
# Outputs:
#   Output of the command
#
# Returns:
#   Status of the command
#######################################
function main {
    parse_arguments "$@"
    require_environment
    case "${COMMAND}" in
        check) compare_settings ;;
        apply) apply_settings ;;
        restore) restore_settings ;;
        apps) install_apps ;;
    esac
}

# Only call main function if script is executed directly, not sourced
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
