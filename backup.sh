#!/bin/sh
# 定期備份使用中的存檔與伺服器設定。由 compose.yml 的 backup 服務執行。
# 手動備份一次：docker compose exec backup sh /backup.sh once
set -u

SAVED=${SAVED:-/saved}
OUT=${OUT:-/backups}
INTERVAL=${INTERVAL:-1800}
KEEP_ALL_DAYS=${KEEP_ALL_DAYS:-2}
KEEP_DAILY_DAYS=${KEEP_DAILY_DAYS:-14}
SETTLE=${SETTLE:-5}
INI="$SAVED/Config/WindowsServer/AstroServerSettings.ini"
NAME_GLOB='20[0-9][0-9]-[01][0-9]-[0-3][0-9]_[0-2][0-9][0-5][0-9][0-5][0-9]'

log() { echo "$(date '+%F %T') $*"; }

for v in "$INTERVAL" "$KEEP_ALL_DAYS" "$KEEP_DAILY_DAYS" "$SETTLE"; do
    case $v in ''|*[!0-9]*) log "錯誤：設定值必須是整數：'$v'"; exit 1 ;; esac
done
[ "$INTERVAL" -ge 60 ] || { log "錯誤：INTERVAL 至少要 60 秒"; exit 1; }

# 最新的一份備份
latest() {
    last=
    for d in "$OUT"/$NAME_GLOB; do [ -d "$d" ] && last=$d; done
    printf '%s' "$last"
}

# 使用中存檔的最新檔案
active_save() {
    name=$(sed -n 's/^ActiveSaveFileDescriptiveName=//p' "$INI" 2>/dev/null | tr -d '\r' | head -n 1)
    [ -n "$name" ] || return 1
    newest=
    for f in "$SAVED/SaveGames/$name\$"*.savegame; do
        [ -f "$f" ] || continue
        if [ -z "$newest" ] || [ "$f" -nt "$newest" ]; then newest=$f; fi
    done
    [ -n "$newest" ] && printf '%s' "$newest"
}

# 回傳 0：完成或不需要備份；1：這次失敗，可以重試
backup_once() {
    src=$(active_save) || { log "找不到使用中的存檔"; return 1; }
    before=$(stat -c '%s %Y' "$src" 2>/dev/null) || return 1
    sleep "$SETTLE"
    [ "$before" = "$(stat -c '%s %Y' "$src" 2>/dev/null)" ] || { log "存檔正在寫入"; return 1; }

    prev=$(latest)
    if [ -n "$prev" ] && cmp -s "$src" "$prev/$(basename "$src")" \
        && cmp -s "$INI" "$prev/AstroServerSettings.ini"; then
        log "沒有變動，略過"
        return 0
    fi

    tmp="$OUT/.tmp.$$"
    rm -rf "$tmp"
    mkdir "$tmp" || { log "無法寫入 $OUT，請確認資料夾存在且擁有者正確"; return 1; }
    # 複製後再比對一次，避免存檔在途中被伺服器換掉
    if cp -p "$src" "$INI" "$tmp/" 2>/dev/null && cmp -s "$src" "$tmp/$(basename "$src")"; then
        dest="$OUT/$(date '+%F_%H%M%S')"
        if [ ! -e "$dest" ] && mv "$tmp" "$dest"; then
            log "已備份 $(basename "$src") 到 $(basename "$dest")"
            return 0
        fi
    fi
    rm -rf "$tmp"
    log "複製失敗"
    return 1
}

# 近期全部保留，較舊的每天只留最後一份，過期的刪除。最新一份永遠保留
prune() {
    now=$(date +%s)
    newest=$(basename "$(latest)")
    set -- "$OUT"/$NAME_GLOB
    while [ $# -gt 0 ]; do
        d=$1; shift
        [ -d "$d" ] || continue
        n=$(basename "$d")
        [ "$n" = "$newest" ] && continue
        day=${n%_*}; t=${n#*_}; hm=${t%??}
        ts=$(date -d "$day ${hm%??}:${hm#??}:${t#????}" +%s 2>/dev/null) || continue
        age=$((now - ts))
        [ "$age" -le $((KEEP_ALL_DAYS * 86400)) ] && continue
        if [ "$age" -le $((KEEP_DAILY_DAYS * 86400)) ]; then
            # 名稱依時間排序，下一份若不是同一天，這份就是當天最後一份
            [ "$(basename "${1:-none}" | cut -c1-10)" = "$day" ] || continue
        fi
        rm -rf "$d" && log "刪除舊備份 $n"
    done
}

run() {
    for try in 1 2 3; do
        if backup_once; then prune; return 0; fi
        [ "$try" -lt 3 ] && sleep 10
    done
    log "這次備份失敗，下次再試"
    return 1
}

if [ "${1:-}" = once ]; then run; exit; fi

trap 'exit 0' TERM INT
rm -rf "$OUT"/.tmp.*   # 上次中斷留下的半成品
log "開始：每 ${INTERVAL} 秒檢查，完整保留 ${KEEP_ALL_DAYS} 天，每日保留 ${KEEP_DAILY_DAYS} 天"
while :; do
    run
    sleep "$INTERVAL" & wait $!
done
