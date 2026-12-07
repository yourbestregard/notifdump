#!/system/bin/sh
# Hentikan daemon + watchdog. Riwayat sengaja TIDAK dihapus; hapus manual bila perlu:
#   su -c rm -rf /data/adb/notifdump
S=/data/adb/notifdump/bin/notifdump.sh
[ -f "$S" ] && sh "$S" stop >/dev/null 2>&1
rm -rf /data/adb/notifdump/bin /data/adb/notifdump/run /data/adb/notifdump/stopped
