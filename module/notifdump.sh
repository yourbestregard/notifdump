#!/system/bin/sh
# notifdump v1.4 — perekam riwayat notifikasi (Magisk / KernelSU / APatch)
# Pakai: notifhist [perintah] [opsi]   (jalankan sebagai root: su -c notifhist ...)

DATA=/data/adb/notifdump
BIN=$DATA/bin                                  # salinan runtime (bertahan saat modul di-update)
[ -f "$BIN/parse.awk" ] || BIN=${0%/*}
MODULE=/data/adb/modules/notifdump
CONF=$DATA/config.conf
LOG=$DATA/history.log
JSONL=$DATA/history.jsonl
STATE=$DATA/state
RUN=$DATA/run
PIDF=$DATA/daemon.pid
WPIDF=$DATA/watchdog.pid
HB=$DATA/heartbeat
STOPF=$DATA/stopped
RSTF=$DATA/restarts
DLOG=$DATA/daemon.log

HB_EVERY=30        # detak daemon tiap N detik
HB_STALE=150       # dianggap macet bila detak lebih tua dari ini
WD_EVERY=60        # watchdog memeriksa tiap N detik

# --- awk: utamakan busybox bawaan root manager, lalu awk sistem ---
AWK=""
for b in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox; do
    [ -x "$b" ] && { AWK="$b awk"; break; }
done
[ -z "$AWK" ] && AWK=awk

# --- konfigurasi default ---
SKIP_ONGOING=1
LOG_CANCEL=1
EXCLUDE=""
MAX_KB=20480
DELAY=1
ACTION_EXPORT=1
ACTION_SHOW=15
UI_LANG=auto
[ -f "$CONF" ] && . "$CONF"

# --- bahasa (Indonesia / English) ---
. "$BIN/lang.sh"
nd_load_strings "$(nd_lang)"

umask 077

dlog() {
    if [ -f "$DLOG" ] && [ "$(du -k "$DLOG" 2>/dev/null | cut -f1)" -gt 512 ] 2>/dev/null; then
        mv -f "$DLOG" "$DLOG.1"
    fi
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$DLOG"
}

lock()   { mkdir -p "$RUN"; n=0; while ! mkdir "$RUN/$1.lock" 2>/dev/null; do n=$((n+1)); [ $n -gt 100 ] && { rm -rf "$RUN/$1.lock"; n=0; }; sleep 0.1; done; }
unlock() { rmdir "$RUN/$1.lock" 2>/dev/null; }

rotate() {
    [ -f "$LOG" ] || return
    sz=$(du -k "$LOG" 2>/dev/null | cut -f1)
    if [ -n "$sz" ] && [ "$sz" -gt "$MAX_KB" ]; then
        mv -f "$LOG" "$LOG.1"; mv -f "$JSONL" "$JSONL.1" 2>/dev/null
        dlog "$(printf "$L_LOG_ROTATED" "$sz")"
    fi
}

# proses notifikasi aktif milik satu paket ("*" = semua)
process() {
    p=$1; tag=$p; [ "$p" = "*" ] && tag=all
    dump=$RUN/dump.$tag
    dumpsys notification --noredact > "$dump" 2>/dev/null || { rm -f "$dump"; return 1; }
    lock write
    rotate
    n=$($AWK -v TARGET="$p" -v STATE="$STATE" -v LOG="$LOG" -v JSONL="$JSONL" \
        -v TZS="$(date +%z)" -v NOW="$(date +%s)" -v SKIP_ONGOING="$SKIP_ONGOING" \
        -v EXCL="$EXCLUDE" -v LANGCODE="$ND_LANG" -f "$BIN/parse.awk" "$dump" 2>>"$DLOG")
    if [ "$p" = "*" ]; then
        for f in "$STATE"/*.seen.tmp; do [ -f "$f" ] && mv -f "$f" "${f%.tmp}"; done
    else
        [ -f "$STATE/$p.seen.tmp" ] && mv -f "$STATE/$p.seen.tmp" "$STATE/$p.seen"
    fi
    unlock write
    rm -f "$dump"
    [ -n "$n" ] && [ "$n" != 0 ] && dlog "$(printf "$L_NEW_NOTIFS" "$p" "$n")"
}

# worker per paket: digabung (debounce) agar notifikasi beruntun tidak memicu banyak dump
on_enqueue() {
    pl=${1#*\[}; pl=${pl#*,}; pl=${pl#*,}; pkg=${pl%%,*}
    [ -z "$pkg" ] && return
    case " $EXCLUDE " in *" $pkg "*) return ;; esac
    : > "$RUN/dirty.$pkg"
    if mkdir "$RUN/w.$pkg" 2>/dev/null; then
        (
            while :; do
                while [ -e "$RUN/dirty.$pkg" ]; do
                    rm -f "$RUN/dirty.$pkg"; sleep "$DELAY"; process "$pkg"
                done
                rmdir "$RUN/w.$pkg" 2>/dev/null
                # cek ulang: event yang datang tepat saat worker selesai
                [ -e "$RUN/dirty.$pkg" ] && mkdir "$RUN/w.$pkg" 2>/dev/null && continue
                break
            done
        ) &
    fi
}

on_cancel() {
    pl=${1#*\[}; pl=${pl%\]*}
    old=$IFS; IFS=,; set -- $pl; IFS=$old
    pkg=$3; id=$4; tg=$5; uid_user=$6; reason=$9
    [ -f "$STATE/$pkg.seen" ] || return
    [ "$tg" = "NULL" ] && tg=null
    pref="$uid_user|$pkg|$id|$tg|"
    title=$($AWK -v P="$pref" -F'\t' 'index($0,P)==1 {print $3; exit}' "$STATE/$pkg.seen")
    found=$($AWK -v P="$pref" 'index($0,P)==1 {print 1; exit}' "$STATE/$pkg.seen")
    [ "$found" = 1 ] || return
    why=$(nd_reason "$reason")
    now=$(date '+%Y-%m-%d %H:%M:%S')
    lock write
    {
        echo "===== $now | $pkg | $L_TAG_REMOVED ====="
        printf '%-13s: %s\n' "$L_F_TITLE" "$title"
        printf '%-13s: %s\n\n' "$L_F_REASON" "$why"
    } >> "$LOG"
    printf '{"event":"removed","time":"%s","time_ms":%s000,"pkg":"%s","title":"%s","reason":"%s","reason_code":%s,"key_prefix":"%s"}\n' \
        "$now" "$(date +%s)" "$pkg" "$title" "$why" "${reason:-0}" "$(echo "$pref" | sed 's/\\/\\\\/g; s/"/\\"/g')" >> "$JSONL"
    unlock write
}

# ================= supervisi proses =================

# kebalkan proses ini (dan semua anaknya) dari Low Memory Killer
protect() { echo -1000 > /proc/$$/oom_score_adj 2>/dev/null || echo -17 > /proc/$$/oom_adj 2>/dev/null; }

# pid hidup DAN memang proses notifdump dengan peran tertentu (anti PID basi)
pid_is() {   # $1 = pid, $2 = peran (daemon|watchdog)
    [ -n "$1" ] && [ -r "/proc/$1/cmdline" ] || return 1
    case "$(tr '\0' ' ' < "/proc/$1/cmdline" 2>/dev/null)" in
        *notifdump.sh*" $2"*) return 0 ;;
    esac
    return 1
}
is_running() { pid_is "$(cat "$PIDF" 2>/dev/null)" daemon; }
wd_running() { pid_is "$(cat "$WPIDF" 2>/dev/null)" watchdog; }

# pid beserta seluruh turunannya (dibaca dari /proc, tidak bergantung versi ps)
tree() {
    cat /proc/[0-9]*/stat 2>/dev/null | $AWK -v R="$1" '
        { pid = $1; sub(/^.*\) /, ""); par[pid] = $2 }
        END { q[1] = R; n = 1
              for (i = 1; i <= n; i++) for (p in par) if (par[p] == q[i]) q[++n] = p
              for (i = n; i >= 1; i--) print q[i] }'
}
kill_tree() {   # TERM dulu, lalu KILL untuk yang membandel (mis. proses macet/terhenti)
    [ -n "$1" ] || return
    ps_list=$(tree "$1")
    for p in $ps_list; do kill "$p" 2>/dev/null; done
    sleep 1
    for p in $ps_list; do kill -0 "$p" 2>/dev/null && kill -9 "$p" 2>/dev/null; done
}

# jalankan peran sebagai proses lepas (sesi baru, tanpa fd terbuka)
spawn() {
    if command -v setsid >/dev/null 2>&1; then
        setsid sh "$BIN/notifdump.sh" "$1" </dev/null >/dev/null 2>&1 &
    else
        nohup sh "$BIN/notifdump.sh" "$1" </dev/null >/dev/null 2>&1 &
    fi
}

module_off() { [ -e "$MODULE/disable" ] || [ -e "$MODULE/remove" ]; }

oom_of() { cat "/proc/$1/oom_score_adj" 2>/dev/null || echo "?"; }

hb_age() {
    t=$(cat "$HB" 2>/dev/null)
    case $t in ''|*[!0-9]*) echo -1 ;; *) echo $(( $(date +%s) - t )) ;; esac
}

note_restart() {   # $1 = kode alasan (dead | hung:N)
    c=$(cut -d' ' -f1 "$RSTF" 2>/dev/null); case $c in ''|*[!0-9]*) c=0 ;; esac
    echo "$((c + 1)) $(date '+%Y-%m-%d %H:%M:%S') $1" > "$RSTF"
    dlog "$(printf "$L_WD_RESTART" "$(nd_why "$1")")"
}

daemon() {
    is_running && [ "$(cat "$PIDF")" != $$ ] && exit 0
    protect
    mkdir -p "$DATA" "$STATE"
    rm -rf "$RUN"; mkdir -p "$RUN"
    rm -f "$STATE"/*.seen.tmp "$HB"   # *.seen dipertahankan agar restart tidak mencatat ulang
    echo $$ > "$PIDF"
    DPID=$$
    dlog "$(printf "$L_DAEMON_START" "$$" "$AWK")"

    # detak: kirim baris ping ke FIFO yang sama dengan logcat. Detak hanya
    # diperbarui bila loop utama benar-benar membaca ping itu -> loop yang macet
    # terdeteksi oleh watchdog. Sekaligus mengawasi balik watchdog.
    TO=""; command -v timeout >/dev/null 2>&1 && TO="timeout 10"
    (
        while kill -0 "$DPID" 2>/dev/null; do
            [ -p "$RUN/ev" ] && $TO sh -c 'echo __ND_PING__ > "$1"' _ "$RUN/ev" 2>/dev/null
            if [ ! -e "$STOPF" ] && ! module_off && ! wd_running; then
                dlog "$L_WD_RESPAWN"; spawn watchdog
            fi
            sleep "$HB_EVERY"
        done
    ) &

    process "*"
    while :; do
        rm -f "$RUN/ev"; mkfifo "$RUN/ev" || { dlog "$L_MKFIFO_FAIL"; sleep 5; continue; }
        logcat -b events -v epoch -T 1 -s notification_enqueue notification_canceled > "$RUN/ev" 2>/dev/null &
        echo $! > "$RUN/logcat.pid"
        date +%s > "$HB"
        while IFS= read -r line; do
            case "$line" in
                __ND_PING__)
                    # daemon ganda (mis. dua spawn bersamaan): yang tidak tercatat di pid file keluar
                    if [ "$(cat "$PIDF" 2>/dev/null)" != "$DPID" ]; then dlog "$(printf "$L_DUP_DAEMON" "$DPID")"; kill_tree "$DPID"; exit 0; fi
                    date +%s > "$HB" ;;
                *notification_enqueue:*) on_enqueue "$line" ;;
                *notification_canceled:*) [ "$LOG_CANCEL" = 1 ] && on_cancel "$line" ;;
            esac
        done < "$RUN/ev"
        kill "$(cat "$RUN/logcat.pid" 2>/dev/null)" 2>/dev/null
        dlog "$L_LOGCAT_STOP"
        sleep 5
    done
}

watchdog() {
    wd_running && [ "$(cat "$WPIDF")" != $$ ] && exit 0
    protect
    echo $$ > "$WPIDF"
    dlog "$(printf "$L_WD_START" "$$")"
    fails=0; strikes=0
    sleep 10                         # beri waktu daemon yang baru di-spawn menulis pid
    last=$(date +%s)
    while :; do
        # Saat HP deep sleep, semua proses berhenti tetapi jam dinding tetap jalan.
        # Bila jeda sejak pemeriksaan terakhir jauh lebih lama dari WD_EVERY, HP baru
        # bangun: detak pasti terlihat "tua" -> jangan dianggap macet, tunggu satu putaran.
        now=$(date +%s); gap=$((now - last)); last=$now
        if [ "$gap" -gt $((WD_EVERY + 45)) ]; then
            strikes=0; sleep "$WD_EVERY"; continue
        fi
        [ "$(cat "$WPIDF" 2>/dev/null)" = "$$" ] || { dlog "$(printf "$L_DUP_WD" "$$")"; exit 0; }
        if [ -e "$STOPF" ]; then dlog "$L_WD_USERSTOP"; rm -f "$WPIDF"; exit 0; fi
        if module_off; then
            dlog "$L_WD_MODOFF"
            kill_tree "$(cat "$PIDF" 2>/dev/null)"; rm -f "$PIDF" "$WPIDF"; exit 0
        fi
        why=""
        if ! is_running; then why="dead"
        else
            a=$(hb_age)
            if [ "$a" -gt "$HB_STALE" ]; then
                strikes=$((strikes + 1))
                # harus terlihat macet di 2 pemeriksaan berturut-turut (tanpa deep sleep di antaranya)
                [ $strikes -ge 2 ] && { why="hung:$a"; kill_tree "$(cat "$PIDF")"; strikes=0; }
            else
                strikes=0
            fi
        fi
        if [ -n "$why" ]; then
            fails=$((fails + 1))
            note_restart "$why"
            # bereskan logcat yatim dari daemon lama (bila daemon mati karena kill -9)
            lp=$(cat "$RUN/logcat.pid" 2>/dev/null)
            [ -n "$lp" ] && case "$(tr '\0' ' ' < "/proc/$lp/cmdline" 2>/dev/null)" in *logcat*) kill "$lp" 2>/dev/null ;; esac
            rm -f "$PIDF"; spawn daemon
            sleep 15; last=$(date +%s)
            # gagal beruntun -> mundur supaya tidak berputar terus
            [ $fails -ge 5 ] && { dlog "$L_WD_BACKOFF"; sleep 600; fails=0; last=$(date +%s); }
        else
            fails=0
        fi
        sleep "$WD_EVERY"
    done
}

start() {
    mkdir -p "$DATA"
    rm -f "$STOPF"
    if is_running; then printf "$L_ALREADY\n" "$(cat "$PIDF")"
    else rm -f "$PIDF"; spawn daemon; fi
    wd_running || { rm -f "$WPIDF"; spawn watchdog; }
    i=0; while [ $i -lt 10 ] && ! { is_running && wd_running; }; do sleep 0.5; i=$((i + 1)); done
    if is_running; then printf "$L_RUNNING\n" "$(cat "$PIDF")"; else printf "$L_START_FAIL\n" "$DLOG"; fi
    wd_running && printf "$L_WD_RUNNING\n" "$(cat "$WPIDF")"
}

stop() {
    : > "$STOPF"                     # cegah watchdog/daemon saling menghidupkan
    if wd_running; then kill_tree "$(cat "$WPIDF")"; fi
    if is_running; then kill_tree "$(cat "$PIDF")"; echo "$L_STOPPED"; else echo "$L_NOT_RUNNING"; fi
    rm -f "$PIDF" "$WPIDF" "$HB"
}

status() {
    if is_running; then
        a=$(hb_age)
        if [ "$a" -ge 0 ] && [ "$a" -le "$HB_STALE" ]; then st=$(printf "$L_ST_RUN" "$(cat "$PIDF")" "$a")
        else st=$(printf "$L_ST_HUNG" "$(cat "$PIDF")" "$a"); fi
    else
        st=$L_ST_DEAD
    fi
    printf '%-9s: %s\n' "$L_K_STATUS" "$st"
    if wd_running; then wst=$(printf "$L_ST_WD_ON" "$(cat "$WPIDF")"); else wst=$L_ST_WD_OFF; fi
    printf '%-9s: %s\n' "Watchdog" "$wst"
    is_running && printf '%-9s: %s\n' "Anti-LMK" "oom_score_adj=$(oom_of "$(cat "$PIDF")") (target -1000)"
    [ -f "$RSTF" ] && printf '%-9s: %s\n' "$L_K_RESTART" "$(printf "$L_ST_RESTART" "$(cut -d' ' -f1 "$RSTF")" "$(cut -d' ' -f2-3 "$RSTF")" "$(nd_why "$(cut -d' ' -f4- "$RSTF")")")"
    if [ -f "$LOG" ]; then
        printf '%-9s: %s\n' "$L_K_LOG" "$(printf "$L_ST_LOG" "$LOG" "$(du -k "$LOG" | cut -f1)" "$(grep -c '| NOTIF' "$LOG")" "$(grep -cE '\| (DIHAPUS|REMOVED) ' "$LOG")")"
    else
        printf '%-9s: %s\n' "$L_K_LOG" "$L_ST_NOLOG"
    fi
    if [ "$UI_LANG" = id ] || [ "$UI_LANG" = en ]; then lst=$L_ST_LANG_SET; else lst=$L_ST_LANG_AUTO; fi
    printf '%-9s: %s\n' "$L_K_LANG" "$lst"
    printf '%-9s: %s\n' "$L_K_CONF" "$CONF"
}

export_log() {
    dst=/sdcard/Download/notifdump-$(date '+%Y%m%d-%H%M%S').txt
    [ -f "$LOG.1" ] && cat "$LOG.1" "$LOG" > "$dst" || cat "$LOG" > "$dst"
    [ -f "$JSONL" ] && cp -f "$JSONL" "${dst%.txt}.jsonl"
    chmod 0660 "$dst" "${dst%.txt}.jsonl" 2>/dev/null
    printf "$L_EXPORTED\n" "$dst"
    [ -f "${dst%.txt}.jsonl" ] && printf "$L_EXPORTED\n" "${dst%.txt}.jsonl"
}

usage() { nd_usage; }

show() {
    N=20; P=""; Q=""; T=""
    while [ $# -gt 0 ]; do
        case $1 in
            -n) N=$2; shift ;;
            -p) P=$2; shift ;;
            -s) Q=$2; shift ;;
            -t) T=$(date +%Y-%m-%d) ;;
            -f) tail -n 40 -f "$LOG"; return ;;
            -h|--help|help) usage; return ;;
            *) printf "$L_UNKNOWN_OPT\n" "$1"; usage; return 1 ;;
        esac
        shift
    done
    [ -f "$LOG" ] || { echo "$L_NO_HISTORY"; status; return; }
    $AWK -v N="$N" -v PKG="$P" -v Q="$Q" -v TODAY="$T" -v FOOT="$L_VIEW_FOOT" -f "$BIN/view.awk" "$LOG"
}

# ---------- dipakai WebUI ----------
webinfo() {
    run=false; pid=0; wd=false; stopped=false
    is_running && { run=true; pid=$(cat "$PIDF"); }
    wd_running && wd=true
    [ -e "$STOPF" ] && stopped=true
    kb=0; [ -f "$LOG" ] && kb=$(du -k "$LOG" | cut -f1)
    lines=0; for f in "$JSONL.1" "$JSONL"; do [ -f "$f" ] && lines=$((lines + $(wc -l < "$f"))); done
    rc=0; rlast=""; rwhy=""
    if [ -f "$RSTF" ]; then rc=$(cut -d' ' -f1 "$RSTF"); rlast=$(cut -d' ' -f2-3 "$RSTF"); rwhy=$(cut -d' ' -f4- "$RSTF" | tr -d '"\\'); fi
    syslang=$(nd_sys_lang)
    printf '{"running":%s,"pid":%s,"watchdog":%s,"stopped":%s,"hb_age":%s,"hb_stale":%s,"oom":"%s","restarts":%s,"restart_last":"%s","restart_why":"%s","log_kb":%s,"entries":%s,"awk":"%s","lang":"%s","sys_lang":"%s","conf":{"UI_LANG":"%s","SKIP_ONGOING":"%s","LOG_CANCEL":"%s","EXCLUDE":"%s","MAX_KB":"%s","DELAY":"%s","ACTION_SHOW":"%s","ACTION_EXPORT":"%s"}}\n' \
        "$run" "$pid" "$wd" "$stopped" "$(hb_age)" "$HB_STALE" "$(oom_of "$pid")" "${rc:-0}" "$rlast" "$rwhy" "${kb:-0}" "$lines" "$AWK" "$ND_LANG" "$syslang" "$UI_LANG" \
        "$SKIP_ONGOING" "$LOG_CANCEL" "$EXCLUDE" "$MAX_KB" "$DELAY" "$ACTION_SHOW" "$ACTION_EXPORT"
}

webdata() {   # $1 = lewati N baris terbaru, $2 = ambil N baris sebelumnya (urutan file)
    skip=${1:-0}; n=${2:-100}
    case $skip in ''|*[!0-9]*) skip=0 ;; esac
    case $n in ''|*[!0-9]*) n=100 ;; esac
    total=0; for f in "$JSONL.1" "$JSONL"; do [ -f "$f" ] && total=$((total + $(wc -l < "$f"))); done
    end=$((total - skip)); start=$((end - n + 1)); [ $start -lt 1 ] && start=1
    [ $end -lt 1 ] && return 0
    cat "$JSONL.1" "$JSONL" 2>/dev/null | $AWK -v S="$start" -v E="$end" 'NR>=S && NR<=E; NR>E{exit}'
}

setconf() {   # $1 = KEY, $2 = nilai dalam base64
    k=$1
    case $k in SKIP_ONGOING|LOG_CANCEL|EXCLUDE|MAX_KB|DELAY|ACTION_SHOW|ACTION_EXPORT|UI_LANG) ;; *) echo "$L_BAD_KEY"; return 1 ;; esac
    v=$(echo "$2" | base64 -d 2>/dev/null | tr -d '"\\$`\n\r;&|<>()' )
    case $k in
        EXCLUDE) ;;
        UI_LANG) case $v in auto|id|en) ;; *) echo "$L_BAD_LANG"; return 1 ;; esac ;;
        *) case $v in ''|*[!0-9]*) echo "$L_BAD_NUM"; return 1 ;; esac ;;
    esac
    mkdir -p "$DATA"; [ -f "$CONF" ] || cp -f "$BIN/config.conf" "$CONF"
    if grep -q "^$k=" "$CONF"; then
        sed -i "s|^$k=.*|$k=\"$v\"|" "$CONF"
    else
        echo "$k=\"$v\"" >> "$CONF"
    fi
    if [ "$k" = UI_LANG ]; then
        UI_LANG=$v
        nd_set_desc "$MODULE/module.prop" "$(nd_lang)"
    fi
    echo "ok"
}

if [ "$(id -u)" != 0 ]; then printf "$L_NEED_ROOT\n" "$*"; exit 1; fi

case $1 in
    daemon)   daemon ;;
    watchdog) watchdog ;;
    start)    start ;;
    stop)     stop ;;
    restart)  stop; sleep 1; start ;;
    status)   status ;;
    scan)     mkdir -p "$RUN" "$STATE"; process "${2:-*}"; echo "$L_DONE" ;;
    export)   export_log ;;
    apps)     [ -f "$LOG" ] && grep '| NOTIF' "$LOG" | cut -d'|' -f2 | sort | uniq -c | sort -rn ;;
    clear)    lock write 2>/dev/null; rm -f "$LOG" "$LOG.1" "$JSONL" "$JSONL.1"; unlock write; echo "$L_CLEARED" ;;
    webinfo)  webinfo ;;
    webdata)  webdata "$2" "$3" ;;
    setconf)  setconf "$2" "$3" ;;
    lang)     case $2 in
                  auto|id|en) setconf UI_LANG "$(printf %s "$2" | base64)" >/dev/null
                              UI_LANG=$2; nd_load_strings "$(nd_lang)"
                              is_running && { stop >/dev/null; sleep 1; start >/dev/null; }
                              status | grep -E "^($L_K_LANG|Bahasa|Language)" ;;
                  *) usage ;;
              esac ;;
    action)
        status; echo
        [ -f "$LOG" ] && $AWK -v N="$ACTION_SHOW" -v FOOT="$L_VIEW_FOOT" -f "$BIN/view.awk" "$LOG"
        [ "$ACTION_EXPORT" = 1 ] && [ -f "$LOG" ] && { echo; export_log; } ;;
    *)        show "$@" ;;
esac
