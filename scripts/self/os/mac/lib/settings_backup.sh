#!/bin/bash
#######################################
# Description:
#   `defaults` の設定を変更する前の値を保存し、元に戻すための関数。
#
# Usage:
#   source lib/settings_backup.sh
#
# Design Rules:
#   - 読み込む側が BACKUP_FILE(保存先の TSV: domain, key, type, value)を設定する。
#   - macOS 標準の /bin/bash (3.2) で動く書き方にする。
#######################################

#######################################
# backup_setting: Save the current value once, so restore can bring it back
#
# Globals:
#   BACKUP_FILE - appended
#
# Arguments:
#   $1 - defaults domain
#   $2 - key
#
# Outputs:
#   None
#
# Returns:
#   0 on success or when already saved, non-zero when the file cannot be written
#######################################
function backup_setting {
    local domain=$1 key=$2 type value
    # 2 回目以降で元の値が失われないよう、記録済みのキーは上書きしない
    grep -q "^${domain}"$'\t'"${key}"$'\t' "${BACKUP_FILE}" 2> /dev/null && return 0
    if value=$(defaults read "${domain}" "${key}" 2> /dev/null); then
        case "$(defaults read-type "${domain}" "${key}")" in
            *boolean)
                type=bool
                [[ ${value} == 1 ]] && value=true || value=false
                ;;
            *integer) type=int ;;
            *float) type=float ;;
            *) type=string ;;
        esac
    else
        type=absent # もともと未設定
        value=-
    fi
    printf '%s\t%s\t%s\t%s\n' "${domain}" "${key}" "${type}" "${value}" >> "${BACKUP_FILE}"
}

#######################################
# normalize_value: Convert a value to the form `defaults read` prints
#
# Globals:
#   None
#
# Arguments:
#   $1 - value
#
# Outputs:
#   1 / 0 for true / false, otherwise the value
#
# Returns:
#   0
#######################################
function normalize_value {
    case "$1" in
        true) echo 1 ;;
        false) echo 0 ;;
        *) echo "$1" ;;
    esac
}

#######################################
# restart_ui: Restart Dock and Finder so they reload the settings
#
# Globals:
#   None
#
# Arguments:
#   $1 - note to show afterwards
#
# Outputs:
#   The note on stdout
#
# Returns:
#   0
#######################################
function restart_ui {
    # Finder でのコピー中は実行しないこと
    killall Dock Finder 2> /dev/null || true
    echo "$1"
}

#######################################
# restore_backup: Put back every saved value
#
# Globals:
#   BACKUP_FILE - read, then removed when everything was restored
#
# Arguments:
#   $1 - note to show after restarting Dock and Finder
#
# Outputs:
#   Result on stdout/stderr
#
# Returns:
#   0 on success or without a backup, 1 when a value could not be restored
#######################################
function restore_backup {
    local note=$1 domain key type value failed=0
    if [[ ! -f ${BACKUP_FILE} ]]; then
        # 復元済み、または未適用。何度実行しても成功にする
        echo "戻す設定はありません(バックアップなし): ${BACKUP_FILE}"
        return 0
    fi
    while IFS=$'\t' read -r domain key type value; do
        if [[ ${type} == absent ]]; then
            # もともと未設定のキーは削除する(書き込みに失敗していた場合は何もしない)
            defaults read "${domain}" "${key}" > /dev/null 2>&1 || continue
            defaults delete "${domain}" "${key}" || failed=1
        else
            defaults write "${domain}" "${key}" "-${type}" "${value}" || failed=1
        fi
    done < "${BACKUP_FILE}"
    restart_ui "${note}"
    if [[ ${failed} -ne 0 ]]; then
        echo "戻せない項目がありました。バックアップは残しています: ${BACKUP_FILE}" >&2
        return 1
    fi
    rm "${BACKUP_FILE}"
    echo "元に戻しました。"
}
