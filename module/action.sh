#!/system/bin/sh
# Tombol "Action" di Magisk 28+, KernelSU, APatch
S=/data/adb/notifdump/bin/notifdump.sh
[ -f "$S" ] || S=${0%/*}/notifdump.sh
sh "$S" action
