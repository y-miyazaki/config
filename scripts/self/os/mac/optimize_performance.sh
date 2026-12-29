#!/bin/bash
#######################################
# Description:
#   Mac を高速化するためのスクリプト。現状の診断、アニメーションなどを抑える設定の適用と復元、
#   キャッシュと古い Docker 資産の削除を行う。
#
# Usage:
#   bash optimize_performance.sh [status|apply|restore|cleanup] [common|local|all] [--yes] [--dry-run]
#
# Design Rules:
#   - common はどの Mac にも使える内容、local は開発ツール(Docker など)を使う Mac 向けの内容。
#   - 定期実行できるように、何度実行しても同じ状態になる(冪等)。
#   - 新しい Mac でも動くように、macOS 標準の /bin/bash (3.2) で動く書き方にする。scripts/lib は使わず、共通処理は lib/settings_backup.sh に置く。
#   - 必須のコマンドは最初に確認する。brew や docker などは掃除の対象なので、なければ飛ばす。
#   - Docker の状態を確認できないときは、削除しない(fail closed)。
#   - NOTE: accepted: 30 日以内に `docker run --rm` で使ったイメージも削除されうる。Why: Docker は
#     最終利用日を記録しない。再取得か再ビルドで戻せる。Revisit: 再取得できないイメージを持つとき。
#
# Output:
#   apply は変更前の値を ${XDG_STATE_HOME:-~/.local/state}/mac_speedup/backup.tsv に保存する。
#######################################

# Error handling: exit on error, unset variable, or failed pipeline
set -euo pipefail

# Secure defaults
umask 027
export LC_ALL=C.UTF-8

# launchd や cron は PATH が最小限なので、Homebrew・Docker・mise の場所を末尾に追加する
PATH="${PATH}:/opt/homebrew/bin:/usr/local/bin:${HOME}/.local/share/mise/shims"

# Script directory and shared functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/self/os/mac/lib/settings_backup.sh
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/lib/settings_backup.sh"

# Global variables
# Dock と Finder を再起動した後の案内
UI_NOTE="一部の設定はログアウト後に反映されます。"
# この日数より長く使っていない Docker のコンテナとイメージを削除する(1 以上の整数)
DOCKER_KEEP_DAYS="${DOCKER_KEEP_DAYS:-30}"
# 引数で決まる値
COMMAND=status
SCOPE=all
ASSUME_YES=false # --yes: cleanup の確認を省略する
DRY_RUN=false    # --dry-run: 実行内容の表示だけ
# apply で変更する前の値の保存先(名前を変える前のバックアップも戻せるように、フォルダ名は変えない)
STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/mac_speedup"
BACKUP_FILE="${STATE_DIR}/backup.tsv"

# apply で変更する設定の一覧。書式は "domain key type value" で、
# `defaults write <domain> <key> -<type> <value>` として実行する。
# 「未設定時」は、キーがない場合の macOS の動き。
COMMON_SETTINGS=(
    # ウィンドウを開くときのアニメーションを無効にする(未設定時: 有効)
    "NSGlobalDomain NSAutomaticWindowAnimationsEnabled bool false"

    # 保存ダイアログなどのリサイズにかける秒数を 0.001 秒にする(未設定時: 約 0.2 秒)
    "NSGlobalDomain NSWindowResizeTime float 0.001"

    # Mission Control の展開アニメーションを 0.1 秒にする。新しい macOS では効かない場合がある
    "com.apple.dock expose-animation-duration float 0.1"

    # Dock からアプリを起動するときのアイコンが跳ねる動きを無効にする(未設定時: 有効)
    "com.apple.dock launchanim bool false"

    # ウィンドウを Dock にしまう効果を、ジニー(未設定時)から軽いスケールに変える
    "com.apple.dock mineffect string scale"

    # Finder の「情報を見る」などのアニメーションを無効にする(未設定時: 有効)
    "com.apple.finder DisableAllAnimations bool true"

    # アクセシビリティの「視差効果を減らす」を有効にする。画面切り替えがフェードになる
    "com.apple.universalaccess reduceMotion bool true"

    # アクセシビリティの「透明度を下げる」を有効にする。メニューバーや Dock の半透明をやめる
    "com.apple.universalaccess reduceTransparency bool true"

    # ネットワーク共有フォルダに .DS_Store を作らない。
    # そのフォルダの表示設定(アイコン位置や並び順)は保存されなくなる
    "com.apple.desktopservices DSDontWriteNetworkStores bool true"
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
Usage: optimize_performance.sh [status|apply|restore|cleanup] [common|local|all] [OPTIONS]

Commands:
  status    現状の診断のみ(省略時。何も変更しない)
  apply     設定を適用する(変更前の値を保存)
  restore   apply で変更した設定を元に戻す
  cleanup   キャッシュと古い Docker 資産を削除する

Scope:
  common    どの Mac にも使える内容
  local     開発ツール(Docker など)を使う Mac 向け
  all       両方(省略時)

Options:
  --dry-run   実行内容の表示だけ(apply と cleanup)
  --yes       cleanup の確認を省略する(定期実行用)
  -h, --help  この説明を表示する

Examples:
  optimize_performance.sh apply common --dry-run
  optimize_performance.sh cleanup --yes
EOF
}

#######################################
# parse_arguments: Set the command, scope and options
#
# Globals:
#   COMMAND, SCOPE, ASSUME_YES, DRY_RUN - written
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
            status | apply | restore | cleanup) COMMAND=$1 ;;
            common | local | all) SCOPE=$1 ;;
            --dry-run) DRY_RUN=true ;;
            --yes) ASSUME_YES=true ;;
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
    # --dry-run を付けたまま別のコマンドが実行されないようにする
    if [[ ${DRY_RUN} == true && ${COMMAND} != apply && ${COMMAND} != cleanup ]]; then
        echo "--dry-run は apply と cleanup でのみ使えます。" >&2
        exit 1
    fi
}

#######################################
# apply_common: Write the settings that differ from the target values
#
# Globals:
#   COMMON_SETTINGS, DRY_RUN, STATE_DIR - read
#
# Arguments:
#   None
#
# Outputs:
#   One line per setting
#
# Returns:
#   0 on success, 1 when a setting could not be saved or written
#######################################
function apply_common {
    local entry domain key type value current expected failed=0 changed=0
    [[ $DRY_RUN == true ]] || mkdir -p "$STATE_DIR"
    for entry in "${COMMON_SETTINGS[@]}"; do
        read -r domain key type value <<< "$entry"
        if [[ $DRY_RUN == true ]]; then
            echo "defaults write $domain $key -$type $value"
            continue
        fi
        # 設定済みならスキップする。defaults read は bool を 1 / 0 で返す
        expected=$(normalize_value "$value")
        if current=$(defaults read "$domain" "$key" 2> /dev/null) && [[ $current == "$expected" ]]; then
            echo "設定済み: $domain $key"
            continue
        fi
        # 変更前の値を保存できなかった項目は、元に戻せなくなるので変更しない
        if ! backup_setting "$domain" "$key"; then
            echo "バックアップ失敗のため未変更: $domain $key" >&2
            failed=1
            continue
        fi
        if defaults write "$domain" "$key" "-$type" "$value" 2> /dev/null; then
            echo "適用: $domain $key = $value"
            changed=1
        else
            echo "失敗: $domain $key" >&2
            failed=1
        fi
    done
    [[ $DRY_RUN == true ]] && return 0
    if ((changed)); then restart_ui "${UI_NOTE}"; fi
    if [[ $failed -ne 0 ]]; then
        echo "失敗した項目は、ターミナルにフルディスクアクセスを許可するか、" >&2
        echo "システム設定 > アクセシビリティ から手動で変更してください。" >&2
    fi
    return "$failed"
}

#######################################
# apply_local: Report that the local scope has nothing to apply
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Message on stdout
#
# Returns:
#   0
#######################################
# Docker のメモリ上限は使い方で適切な値が変わるため、Docker Desktop 側で管理する
function apply_local {
    echo "[local] 適用する設定はありません。"
}

#######################################
# cleanup_common: Delete caches of common development tools
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Result of each tool
#
# Returns:
#   0 on success, 1 when a tool failed
#######################################
# 再ダウンロードできるものだけが対象。次回利用時はダウンロードのため一時的に遅くなる
function cleanup_common {
    local failed=0
    # Homebrew: 旧バージョンのパッケージと、ダウンロード済みファイルをすべて削除
    if has_command brew; then
        run_step "Homebrew の古いバージョンとキャッシュを削除しますか?" brew cleanup --prune=all || failed=1
    fi
    # npm: ~/.npm のパッケージキャッシュをすべて削除(--force は全削除に必須)
    if has_command npm; then
        run_step "npm のキャッシュを削除しますか?" npm cache clean --force || failed=1
    fi
    # pip: ダウンロード済みパッケージとビルド済み wheel をすべて削除。
    # キャッシュが空のとき pip はエラー終了することがあるため、失敗扱いにしない
    if has_command pip3; then
        run_step "pip のキャッシュを削除しますか?" pip3 cache purge || true
    fi
    return "$failed"
}

#######################################
# cleanup_docker: Delete containers, images and build cache unused for DOCKER_KEEP_DAYS
#
# Globals:
#   DOCKER_KEEP_DAYS, DRY_RUN - read
#
# Arguments:
#   None
#
# Outputs:
#   Targets on stdout, reasons for skipping on stderr
#
# Returns:
#   0 on success or when Docker is not running, 1 on invalid input, unreadable state or failed delete
#######################################
function cleanup_docker {
    local cutoff containers images id tags refs="" removing="" failed=0
    if ! has_command docker || ! docker info > /dev/null 2>&1; then
        echo "Docker が起動していないためスキップします。"
        return 0
    fi
    # 数値でない指定は、想定外の削除につながるので中止する
    if ! [[ ${DOCKER_KEEP_DAYS} =~ ^[1-9][0-9]*$ ]]; then
        echo "DOCKER_KEEP_DAYS は 1 以上の整数にしてください: ${DOCKER_KEEP_DAYS}" >&2
        return 1
    fi
    cutoff=$(date -u -v-"${DOCKER_KEEP_DAYS}"d +%Y-%m-%dT%H:%M:%S) || return 1

    # 古いコンテナを削除。コンテナ内だけの変更は戻せない。ボリュームと bind mount 先は残る
    if ! containers=$(list_old_containers "${cutoff}"); then
        echo "コンテナの状態を確認できないため、Docker の削除を中止します。" >&2
        return 1
    fi
    containers=${containers//$'\n'/ }
    if [[ -n ${containers} ]]; then
        print_section "${DOCKER_KEEP_DAYS} 日以上使っていないコンテナ"
        for id in ${containers}; do docker inspect --format '{{.Name}} (停止: {{.State.FinishedAt}})' "${id}"; done
        # shellcheck disable=SC2086 # ID を引数に分けて渡す
        run_step "上記のコンテナを削除しますか?" docker rm ${containers} || failed=1
    fi

    # 古い未使用イメージを削除(-f は付けないので、使用中のものは消えない)
    # dry-run はコンテナが残っているので、削除予定のものを使用中から除いて数える。
    # 実行時は、削除を断った場合や失敗した場合に備えて、残っているコンテナをすべて使用中とする
    if [[ ${DRY_RUN} == true ]]; then removing=${containers}; fi
    if ! images=$(list_old_images "${cutoff}" "${removing}"); then
        echo "イメージの状態を確認できないため、イメージの削除を中止します。" >&2
        return 1
    fi
    images=${images//$'\n'/ }
    if [[ -n ${images} ]]; then
        print_section "${DOCKER_KEEP_DAYS} 日以上前の未使用イメージ"
        # 複数のタグを持つイメージは ID 指定では削除できないため、タグがあればタグで指定する
        for id in ${images}; do
            tags=$(docker image inspect --format '{{join .RepoTags " "}}' "${id}") || return 1
            echo "${id} ${tags}"
            refs="${refs} ${tags:-${id}}"
        done
        # shellcheck disable=SC2086 # 参照を引数に分けて渡す
        run_step "上記のイメージを削除しますか?" docker rmi ${refs} || failed=1
    fi

    # DOCKER_KEEP_DAYS 日以上使っていないビルドキャッシュを削除
    run_step "古いビルドキャッシュを削除しますか?" \
        docker builder prune -f --filter "until=$((DOCKER_KEEP_DAYS * 24))h" || failed=1
    return "${failed}"
}

#######################################
# cleanup_local: Delete caches of uv, pre-commit and mise, and old Docker resources
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Result of each tool
#
# Returns:
#   0 on success, 1 when a step failed
#######################################
function cleanup_local {
    local failed=0
    # uv: どの環境からも参照されていないキャッシュだけを削除
    if has_command uv; then
        run_step "uv の未使用キャッシュを削除しますか?" uv cache prune || failed=1
    fi
    # pre-commit: どの設定ファイルからも使われていないフック環境を削除
    if has_command pre-commit; then
        run_step "pre-commit の未使用環境を削除しますか?" pre-commit gc || failed=1
    fi
    # mise: バージョン一覧などのキャッシュを削除(インストール済みツールは残る)
    if has_command mise; then
        run_step "mise のキャッシュを削除しますか?" mise cache clear || failed=1
    fi
    cleanup_docker || failed=1
    return "$failed"
}

#######################################
# confirm: Ask a yes/no question
#
# Globals:
#   None
#
# Arguments:
#   $1 - question
#
# Outputs:
#   Prompt on stderr
#
# Returns:
#   0 for y/Y, 1 otherwise or without input
#######################################
function confirm {
    local answer
    read -r -p "$1 [y/N] " answer || return 1
    [[ ${answer} == [yY] ]]
}

#######################################
# has_command: Whether a command is available
#
# Globals:
#   None
#
# Arguments:
#   $1 - command name
#
# Outputs:
#   None
#
# Returns:
#   0 when found, 1 otherwise
#######################################
function has_command {
    command -v "$1" > /dev/null 2>&1
}

#######################################
# list_old_containers: Print IDs of containers stopped before the cutoff
#
# Globals:
#   None
#
# Arguments:
#   $1 - cutoff (UTC, YYYY-MM-DDTHH:MM:SS)
#
# Outputs:
#   One container ID per line
#
# Returns:
#   0 on success, 1 when Docker cannot be queried
#######################################
# 一度も起動していないコンテナは作成日時で判定する。Docker の日時は ISO 8601 なので文字列で比較できる
function list_old_containers {
    local cutoff=$1 ids id times finished created last
    ids=$(docker ps -aq --filter status=exited --filter status=created --filter status=dead) || return 1
    for id in ${ids}; do
        times=$(docker inspect --format '{{.State.FinishedAt}} {{.Created}}' "${id}") || return 1
        read -r finished created <<< "${times}"
        last=${finished}
        if [[ ${last} == 0001-* ]]; then last=${created}; fi
        if [[ -n ${last} && ${last:0:19} < ${cutoff} ]]; then echo "${id}"; fi
    done
}

#######################################
# list_old_images: Print IDs of unused images tagged before the cutoff
#
# Globals:
#   None
#
# Arguments:
#   $1 - cutoff (UTC, YYYY-MM-DDTHH:MM:SS)
#   $2 - container IDs that will be removed (space separated)
#
# Outputs:
#   One image ID per line
#
# Returns:
#   0 on success, 1 when Docker cannot be queried
#######################################
# 削除予定のコンテナは使用中に数えない(dry-run でも同じ結果にするため)。日時が不明なイメージは残す
function list_old_images {
    local cutoff=$1 removing=$2 used="" containers images id image tagged
    containers=$(docker ps -aq --no-trunc) || return 1
    for id in ${containers}; do
        [[ " ${removing} " == *" ${id:0:12} "* ]] && continue
        image=$(docker inspect --format '{{.Image}}' "${id}") || return 1
        used="${used} ${image}"
    done
    images=$(docker images -q --no-trunc | sort -u) || return 1
    for id in ${images}; do
        [[ " ${used} " == *" ${id} "* ]] && continue
        tagged=$(docker image inspect --format '{{.Metadata.LastTagTime}}' "${id}") || return 1
        [[ -z ${tagged} || ${tagged} == 0001-* ]] && continue
        # 出力は "2026-01-01 12:00:00.5 +0000 UTC" の形。UTC 以外は比較できないので残す(fail closed)
        [[ ${tagged} == *" +0000 UTC" || ${tagged} == *Z ]] || continue
        tagged=${tagged/ /T}
        if [[ ${tagged:0:19} < ${cutoff} ]]; then echo "${id}"; fi
    done
}

#######################################
# print_section: Print a heading
#
# Globals:
#   None
#
# Arguments:
#   $1 - title
#
# Outputs:
#   Heading on stdout
#
# Returns:
#   0
#######################################
function print_section {
    printf '\n== %s ==\n' "$1"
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
    for name in defaults killall date; do
        if ! has_command "${name}"; then
            echo "必要なコマンドがありません: ${name}" >&2
            exit 1
        fi
    done
}

#######################################
# restore_common: Put back the values saved by apply
#
# Globals:
#   BACKUP_FILE - read, then removed
#
# Arguments:
#   None
#
# Outputs:
#   Result on stdout/stderr
#
# Returns:
#   0 on success or without a backup, 1 when a value could not be restored
#######################################
function restore_common {
    restore_backup "${UI_NOTE}"
}

#######################################
# restore_local: Report that the local scope has nothing to restore
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Message on stdout
#
# Returns:
#   0
#######################################
function restore_local {
    echo "[local] 元に戻す設定はありません。"
}

#######################################
# run_step: Run a deleting command after confirmation
#
# Globals:
#   DRY_RUN, ASSUME_YES - read
#
# Arguments:
#   $1 - question
#   $@ - command
#
# Outputs:
#   Planned command with --dry-run
#
# Returns:
#   0 when skipped, otherwise the status of the command
#######################################
function run_step {
    local question=$1
    shift
    if [[ $DRY_RUN == true ]]; then
        echo "予定: $*"
        return 0
    fi
    [[ $ASSUME_YES == true ]] || confirm "$question" || return 0
    "$@"
}

#######################################
# status_common: Show system, memory, disk and CPU usage
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Report on stdout
#
# Returns:
#   0
#######################################
function status_common {
    print_section "[common] システム"
    echo "macOS $(sw_vers -productVersion) / $(sysctl -n machdep.cpu.brand_string) / メモリ $(($(sysctl -n hw.memsize) / 1073741824))GB"
    uptime

    print_section "[common] メモリ"
    sysctl -n vm.swapusage
    memory_pressure | tail -1 || true

    print_section "[common] ディスク"
    df -h /System/Volumes/Data

    print_section "[common] CPU 使用率 上位"
    ps -Ao pcpu,rss,comm -r | head -8 | sed 's|/.*/| |' || true

    print_section "[common] 手動で見直すと効果がある項目"
    cat << 'EOF'
- 長期間再起動していなければ再起動する(スワップが解消される)
- システム設定 > 一般 > ログイン項目と機能拡張 で不要な常駐アプリを外す
EOF
}

#######################################
# status_local: Show Docker usage and tool caches
#
# Globals:
#   None
#
# Arguments:
#   None
#
# Outputs:
#   Report on stdout
#
# Returns:
#   0
#######################################
function status_local {
    print_section "[local] Docker"
    if has_command docker && docker info > /dev/null 2>&1; then
        docker system df || true
    else
        echo "Docker は起動していません。"
    fi

    print_section "[local] 開発ツールのキャッシュ"
    du -sh "$HOME/Library/Caches" "$HOME/.cache" "$HOME/.npm" 2> /dev/null || true

    # 保護が弱くなる変更なので、ウイルス対策の設定はスクリプトで変えず、案内だけにする
    echo "ウイルス対策ソフトを使っている場合は、開発ディレクトリの除外設定を検討してください(組織の規定を確認すること)。"
}

#######################################
# main: Run the command for each selected scope
#
# Globals:
#   COMMAND, SCOPE - read
#
# Arguments:
#   $@ - command line arguments
#
# Outputs:
#   Output of the command
#
# Returns:
#   0 on success, 1 when a scope failed
#######################################
function main {
    local target result=0
    parse_arguments "$@"
    require_environment
    for target in common local; do
        [[ ${SCOPE} == all || ${SCOPE} == "${target}" ]] || continue
        "${COMMAND}_${target}" || result=1
    done
    return "${result}"
}

# Only call main function if script is executed directly, not sourced
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
