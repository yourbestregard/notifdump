# view.awk — tampilkan N blok terakhir dari history.log, opsional filter paket / kata kunci
# -v FOOT="..." format baris penutup (diterjemahkan oleh notifdump.sh)
# -v N=20  -v PKG=com.whatsapp  -v Q="kata"  -v TODAY="2026-11-10" (opsional)
function flush() {
    if (blk == "") return
    if (PKG != "" && index(hdr, "| " PKG " |") == 0) { blk = ""; return }
    if (Q != "" && index(tolower(blk), tolower(Q)) == 0) { blk = ""; return }
    if (TODAY != "" && index(hdr, "===== " TODAY " ") != 1) { blk = ""; return }
    c++; buf[c % N] = blk; blk = ""
}
BEGIN { if (N + 0 <= 0) N = 20; c = 0; blk = "" }
/^===== / { flush(); hdr = $0; blk = $0; next }
{ if (blk != "") blk = blk "\n" $0 }
END {
    flush()
    s = (c > N) ? c - N + 1 : 1
    for (i = s; i <= c; i++) print buf[i % N]
    if (FOOT == "") FOOT = "-- %d entries shown (of %d matching) --"
    printf FOOT "\n", (c > N ? N : c), c
}
