#!/bin/sh
# Build ZIP modul yang siap di-flash / Build the flashable module ZIP
#   ./build.sh            -> out/notifdump-<versi>.zip
set -e
cd "$(dirname "$0")"

VER=$(sed -n 's/^version=//p' module/module.prop)
[ -n "$VER" ] || { echo "version tidak ditemukan di module/module.prop"; exit 1; }

# pastikan tidak ada CRLF (skrip akan gagal di Android)
if grep -rlI "$(printf '\r')" module >/dev/null 2>&1; then
    echo "ERROR: ada file berakhiran CRLF di module/:"; grep -rlI "$(printf '\r')" module; exit 1
fi

mkdir -p out
OUT="out/notifdump-$VER.zip"
rm -f "$OUT"
chmod 755 module/*.sh module/system/bin/notifhist module/META-INF/com/google/android/update-binary
(cd module && zip -r -X -9 "../$OUT" . -x '.*' >/dev/null)
echo "OK: $OUT"
