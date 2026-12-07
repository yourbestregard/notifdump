# lang.sh — deteksi bahasa & teks antarmuka (Indonesia / English)
# Di-source oleh notifdump.sh, customize.sh, dan service.sh.
# UI_LANG (config): auto = ikuti bahasa sistem, id = Indonesia, en = English

# Bahasa sistem Android. Indonesia memakai kode "id"; Android/Java lama memakai "in".
nd_sys_lang() {
    _l=$(getprop persist.sys.locale 2>/dev/null)
    [ -z "$_l" ] && _l=$(getprop ro.product.locale 2>/dev/null)
    [ -z "$_l" ] && _l=$(getprop persist.sys.language 2>/dev/null)
    [ -z "$_l" ] && _l=$(getprop ro.product.locale.language 2>/dev/null)
    case $_l in id|id[-_]*|in|in[-_]*) echo id ;; *) echo en ;; esac
}

nd_lang() { case "$UI_LANG" in id|en) echo "$UI_LANG" ;; *) nd_sys_lang ;; esac }

# deskripsi modul di daftar root manager, ikut bahasa
nd_desc() {
    if [ "$1" = id ]; then
        echo "Mencatat riwayat notifikasi lengkap (waktu, aplikasi, judul, isi penuh, channel, alasan dihapus). Buka WebUI untuk melihat, mencari, mensortir, dan mengekspor. Terminal: su -c notifhist"
    else
        echo "Records full notification history (time, app, title, full text, channel, removal reason). Open the WebUI to browse, search, sort and export. Terminal: su -c notifhist"
    fi
}
nd_set_desc() {   # $1 = file module.prop, $2 = bahasa
    [ -f "$1" ] || return
    _d=$(nd_desc "$2")
    _t="$1.tmp.$$"
    { grep -v '^description=' "$1"; echo "description=$_d"; } > "$_t" && cat "$_t" > "$1"
    rm -f "$_t"
}

nd_load_strings() {
ND_LANG=$1
if [ "$ND_LANG" = id ]; then
    # --- daemon.log ---
    L_LOG_ROTATED="log dirotasi (%s KB)"
    L_NEW_NOTIFS="%s: %s notifikasi baru"
    L_DAEMON_START="daemon mulai (pid %s, awk: %s)"
    L_WD_RESPAWN="daemon: watchdog tidak ada, dijalankan ulang"
    L_MKFIFO_FAIL="mkfifo gagal"
    L_DUP_DAEMON="daemon ganda %s keluar"
    L_LOGCAT_STOP="logcat berhenti, mulai ulang dalam 5 detik"
    L_WD_START="watchdog mulai (pid %s)"
    L_DUP_WD="watchdog ganda %s keluar"
    L_WD_USERSTOP="watchdog: dihentikan pengguna"
    L_WD_MODOFF="watchdog: modul dinonaktifkan/dihapus, daemon dihentikan"
    L_WD_BACKOFF="watchdog: 5x gagal beruntun, jeda 10 menit"
    L_WD_RESTART="watchdog: %s -> daemon dijalankan ulang"
    L_WHY_DEAD="daemon mati"
    L_WHY_HUNG="daemon macet (detak %s dtk lalu)"
    # --- history.log ---
    L_TAG_REMOVED="DIHAPUS"
    L_F_TITLE="Judul"
    L_F_REASON="Alasan"
    # --- perintah ---
    L_ALREADY="Daemon sudah berjalan (pid %s)."
    L_RUNNING="Daemon berjalan (pid %s)."
    L_START_FAIL="Gagal menjalankan daemon, cek %s"
    L_WD_RUNNING="Watchdog berjalan (pid %s)."
    L_STOPPED="Daemon dihentikan."
    L_NOT_RUNNING="Daemon tidak berjalan."
    L_ST_RUN="BERJALAN (pid %s, detak %s dtk lalu)"
    L_ST_HUNG="MACET? (pid %s, detak terakhir %s dtk lalu)"
    L_ST_DEAD="MATI"
    L_ST_WD_ON="aktif (pid %s)"
    L_ST_WD_OFF="mati"
    L_ST_RESTART="%sx (terakhir %s: %s)"
    L_ST_LOG="%s (%s KB, %s notifikasi, %s penghapusan)"
    L_ST_NOLOG="belum ada"
    L_ST_LANG_AUTO="Indonesia (otomatis dari sistem)"
    L_ST_LANG_SET="Indonesia"
    L_K_STATUS="Status"; L_K_LANG="Bahasa"; L_K_RESTART="Restart"; L_K_LOG="Log"; L_K_CONF="Config"
    L_EXPORTED="Diekspor ke: %s"
    L_UNKNOWN_OPT="Opsi tidak dikenal: %s"
    L_NO_HISTORY="Belum ada riwayat. Status daemon:"
    L_DONE="Selesai."
    L_CLEARED="Riwayat dihapus."
    L_BAD_KEY="kunci tidak valid"
    L_BAD_NUM="nilai harus angka"
    L_BAD_LANG="nilai harus auto, id, atau en"
    L_NEED_ROOT="Jalankan sebagai root: su -c notifhist %s"
    L_VIEW_FOOT="-- %d entri ditampilkan (dari %d yang cocok) --"
    # --- installer ---
    L_I_MANAGER="- Root manager: %s"
    L_I_NEED_API="! Butuh Android 8.0 (API 26) atau lebih baru"
    L_I_CONF_NEW="- Config dibuat: %s"
    L_I_CONF_KEEP="- Config lama dipertahankan"
    L_I_STARTING="- Menjalankan daemon + watchdog sekarang"
    L_I_RECOVERY="- Dipasang dari recovery: daemon jalan setelah boot"
    L_I_HISTORY="- Riwayat: %s"
    L_I_VIEW="- Lihat lewat WebUI, tombol Action, atau: su -c notifhist"
    L_I_LANG="- Bahasa: Indonesia (ubah lewat WebUI → Pengaturan)"
else
    L_LOG_ROTATED="log rotated (%s KB)"
    L_NEW_NOTIFS="%s: %s new notification(s)"
    L_DAEMON_START="daemon started (pid %s, awk: %s)"
    L_WD_RESPAWN="daemon: watchdog missing, respawning it"
    L_MKFIFO_FAIL="mkfifo failed"
    L_DUP_DAEMON="duplicate daemon %s exiting"
    L_LOGCAT_STOP="logcat stopped, restarting in 5 seconds"
    L_WD_START="watchdog started (pid %s)"
    L_DUP_WD="duplicate watchdog %s exiting"
    L_WD_USERSTOP="watchdog: stopped by user"
    L_WD_MODOFF="watchdog: module disabled/removed, daemon stopped"
    L_WD_BACKOFF="watchdog: 5 failures in a row, pausing for 10 minutes"
    L_WD_RESTART="watchdog: %s -> daemon restarted"
    L_WHY_DEAD="daemon dead"
    L_WHY_HUNG="daemon hung (heartbeat %ss ago)"
    L_TAG_REMOVED="REMOVED"
    L_F_TITLE="Title"
    L_F_REASON="Reason"
    L_ALREADY="Daemon already running (pid %s)."
    L_RUNNING="Daemon running (pid %s)."
    L_START_FAIL="Failed to start daemon, check %s"
    L_WD_RUNNING="Watchdog running (pid %s)."
    L_STOPPED="Daemon stopped."
    L_NOT_RUNNING="Daemon is not running."
    L_ST_RUN="RUNNING (pid %s, heartbeat %ss ago)"
    L_ST_HUNG="HUNG? (pid %s, last heartbeat %ss ago)"
    L_ST_DEAD="NOT RUNNING"
    L_ST_WD_ON="active (pid %s)"
    L_ST_WD_OFF="off"
    L_ST_RESTART="%sx (last %s: %s)"
    L_ST_LOG="%s (%s KB, notifications: %s, removals: %s)"
    L_ST_NOLOG="none yet"
    L_ST_LANG_AUTO="English (automatic, from system)"
    L_ST_LANG_SET="English"
    L_K_STATUS="Status"; L_K_LANG="Language"; L_K_RESTART="Restarts"; L_K_LOG="Log"; L_K_CONF="Config"
    L_EXPORTED="Exported to: %s"
    L_UNKNOWN_OPT="Unknown option: %s"
    L_NO_HISTORY="No history yet. Daemon status:"
    L_DONE="Done."
    L_CLEARED="History cleared."
    L_BAD_KEY="invalid key"
    L_BAD_NUM="value must be a number"
    L_BAD_LANG="value must be auto, id or en"
    L_NEED_ROOT="Run as root: su -c notifhist %s"
    L_VIEW_FOOT="-- %d entries shown (of %d matching) --"
    L_I_MANAGER="- Root manager: %s"
    L_I_NEED_API="! Requires Android 8.0 (API 26) or newer"
    L_I_CONF_NEW="- Config created: %s"
    L_I_CONF_KEEP="- Existing config kept"
    L_I_STARTING="- Starting daemon + watchdog now"
    L_I_RECOVERY="- Installed from recovery: daemon starts after boot"
    L_I_HISTORY="- History: %s"
    L_I_VIEW="- View it in the WebUI, the Action button, or: su -c notifhist"
    L_I_LANG="- Language: English (change it in WebUI → Settings)"
fi
}

# alasan notifikasi dihapus (kode dari NotificationListenerService.REASON_*)
nd_reason() {
    if [ "$ND_LANG" = id ]; then
        case $1 in
            1) echo "diketuk pengguna" ;;            2) echo "diusap/dihapus pengguna" ;;
            3) echo "hapus semua" ;;                 4) echo "error" ;;
            5) echo "paket berubah" ;;               6) echo "pengguna dihentikan" ;;
            7) echo "paket diblokir" ;;              8) echo "dibatalkan aplikasi" ;;
            9) echo "semua dibatalkan aplikasi" ;;   10|11) echo "dihapus listener" ;;
            12) echo "ringkasan grup dihapus" ;;     13) echo "optimasi grup" ;;
            14) echo "paket disuspend" ;;            15) echo "profil dimatikan" ;;
            17) echo "channel dimatikan" ;;          18) echo "ditunda (snooze)" ;;
            19) echo "kedaluwarsa (timeout)" ;;      20) echo "channel dihapus" ;;
            *) echo "kode $1" ;;
        esac
    else
        case $1 in
            1) echo "tapped by user" ;;              2) echo "dismissed by user" ;;
            3) echo "clear all" ;;                   4) echo "error" ;;
            5) echo "package changed" ;;             6) echo "user stopped" ;;
            7) echo "package banned" ;;              8) echo "cancelled by app" ;;
            9) echo "all cancelled by app" ;;        10|11) echo "removed by listener" ;;
            12) echo "group summary removed" ;;      13) echo "group optimization" ;;
            14) echo "package suspended" ;;          15) echo "profile turned off" ;;
            17) echo "channel disabled" ;;           18) echo "snoozed" ;;
            19) echo "timed out" ;;                  20) echo "channel removed" ;;
            *) echo "code $1" ;;
        esac
    fi
}

# alasan restart watchdog disimpan sebagai kode (dead / hung:N) agar bisa diterjemahkan
nd_why() {
    case $1 in
        dead) echo "$L_WHY_DEAD" ;;
        hung:*) printf "$L_WHY_HUNG" "${1#hung:}" ;;
        # format lama (v1.2/v1.3) tersimpan sebagai teks Indonesia
        "daemon mati") echo "$L_WHY_DEAD" ;;
        "daemon macet (detak "*) _n=${1#*detak }; printf "$L_WHY_HUNG" "${_n%% *}" ;;
        *) echo "$1" ;;
    esac
}

nd_usage() {
if [ "$ND_LANG" = id ]; then cat <<EOF
notifhist — riwayat notifikasi

  notifhist                  tampilkan 20 notifikasi terakhir
  notifhist -n 50            tampilkan 50 terakhir
  notifhist -p com.whatsapp  filter berdasarkan paket aplikasi
  notifhist -s "kata"        cari kata (judul/isi), tidak peka huruf besar
  notifhist -t               hanya hari ini
  notifhist -f               pantau langsung (Ctrl+C untuk berhenti)
  notifhist apps             daftar aplikasi + jumlah notifikasi
  notifhist export           salin riwayat ke /sdcard/Download
  notifhist status|start|stop|restart   (start juga menyalakan watchdog)
  notifhist lang auto|id|en  ganti bahasa (auto = ikuti sistem)
  notifhist clear            hapus semua riwayat
Opsi dapat digabung, mis.: notifhist -p com.whatsapp -s rapat -n 100
Konfigurasi: $CONF
EOF
else cat <<EOF
notifhist — notification history

  notifhist                  show the last 20 notifications
  notifhist -n 50            show the last 50
  notifhist -p com.whatsapp  filter by app package
  notifhist -s "word"        search text (title/body), case-insensitive
  notifhist -t               today only
  notifhist -f               follow live (Ctrl+C to stop)
  notifhist apps             list apps + notification counts
  notifhist export           copy history to /sdcard/Download
  notifhist status|start|stop|restart   (start also launches the watchdog)
  notifhist lang auto|id|en  change language (auto = follow system)
  notifhist clear            delete all history
Options can be combined, e.g.: notifhist -p com.whatsapp -s meeting -n 100
Config: $CONF
EOF
fi
}
