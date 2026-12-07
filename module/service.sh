#!/system/bin/sh
# Dijalankan otomatis saat boot (Magisk / KernelSU / APatch)
MODDIR=${0%/*}
DATA=/data/adb/notifdump
BIN=$DATA/bin
# sinkronkan salinan runtime dengan versi modul yang terpasang
mkdir -p "$BIN"
for f in notifdump.sh lang.sh parse.awk view.awk config.conf; do cp -f "$MODDIR/$f" "$BIN/$f"; done
chmod 0700 "$DATA" "$BIN"; chmod 0755 "$BIN/notifdump.sh"
rm -f "$DATA"/state/*.seen   # notifikasi lama hilang setelah reboot
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 3; done
# deskripsi modul ikut bahasa (sistem bisa saja diganti bahasanya sejak boot sebelumnya)
UI_LANG=auto
[ -f "$DATA/config.conf" ] && . "$DATA/config.conf"
. "$BIN/lang.sh"
nd_set_desc "$MODDIR/module.prop" "$(nd_lang)"
sleep 10
sh "$BIN/notifdump.sh" start >/dev/null 2>&1
