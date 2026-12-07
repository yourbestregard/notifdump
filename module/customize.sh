# Installer (dipakai Magisk, KernelSU, dan APatch)
SKIPUNZIP=0

DATA=/data/adb/notifdump
BIN=$DATA/bin

# bahasa: pakai UI_LANG dari config lama bila ada, selain itu ikut sistem
UI_LANG=auto
[ -f "$DATA/config.conf" ] && UI_LANG=$(sed -n 's/^UI_LANG="\{0,1\}\([a-z]*\)"\{0,1\}.*/\1/p' "$DATA/config.conf" | tail -n 1)
. "$MODPATH/lang.sh"
nd_load_strings "$(nd_lang)"
nd_set_desc "$MODPATH/module.prop" "$ND_LANG"

if [ "$KSU" = "true" ]; then ui_print "$(printf "$L_I_MANAGER" "KernelSU ($KSU_VER_CODE)")"
elif [ "$APATCH" = "true" ]; then ui_print "$(printf "$L_I_MANAGER" "APatch ($APATCH_VER_CODE)")"
else ui_print "$(printf "$L_I_MANAGER" "Magisk ($MAGISK_VER_CODE)")"; fi

[ "$API" -lt 26 ] && abort "$L_I_NEED_API"

mkdir -p "$DATA/state"
if [ ! -f "$DATA/config.conf" ]; then
  cp -f "$MODPATH/config.conf" "$DATA/config.conf"
  ui_print "$(printf "$L_I_CONF_NEW" "$DATA/config.conf")"
else
  # config lama dari v1.3 ke bawah belum punya UI_LANG
  grep -q '^UI_LANG=' "$DATA/config.conf" || printf '\n# Bahasa / Language: auto | id | en\nUI_LANG=auto\n' >> "$DATA/config.conf"
  ui_print "$L_I_CONF_KEEP"
fi
ui_print "$L_I_LANG"

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/notifdump.sh" 0 0 0755
set_perm "$MODPATH/system/bin/notifhist" 0 2000 0755

# hentikan versi lama (v1.0/v1.1 tanpa watchdog maupun v1.2+)
if [ -f "$BIN/notifdump.sh" ]; then
  sh "$BIN/notifdump.sh" stop >/dev/null 2>&1
else
  OLD=$(cat "$DATA/daemon.pid" 2>/dev/null)
  if [ -n "$OLD" ] && tr '\0' ' ' < "/proc/$OLD/cmdline" 2>/dev/null | grep -q notifdump.sh; then
    for c in $(cat /proc/[0-9]*/stat 2>/dev/null | awk -v P="$OLD" '{p=$1; sub(/^.*\) /,""); if ($2==P) print p}'); do
      pkill -P "$c" 2>/dev/null; kill "$c" 2>/dev/null
    done
    kill "$OLD" 2>/dev/null
  fi
  rm -f "$DATA/daemon.pid"
fi

# salinan runtime di luar folder modul -> bisa langsung jalan tanpa reboot
mkdir -p "$BIN"
for f in notifdump.sh lang.sh parse.awk view.awk config.conf; do cp -f "$MODPATH/$f" "$BIN/$f"; done
chmod 0700 "$DATA" "$BIN"; chmod 0600 "$DATA/config.conf"; chmod 0755 "$BIN/notifdump.sh"

if [ "$BOOTMODE" = "true" ]; then
  ui_print "$L_I_STARTING"
  sh "$BIN/notifdump.sh" start </dev/null 2>&1 | while read -r l; do ui_print "  $l"; done
else
  ui_print "$L_I_RECOVERY"
fi

ui_print "$(printf "$L_I_HISTORY" "$DATA/history.log")"
ui_print "$L_I_VIEW"
