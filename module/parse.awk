# parse.awk — mem-parse output `dumpsys notification --noredact`
# Kompatibel: busybox awk, one-true-awk (Android /system/bin/awk), mawk, gawk.
#
# Variabel (-v):
#   TARGET        nama paket, atau "*" untuk semua
#   STATE         direktori state (file <pkg>.seen)
#   LOG           file log teks (append)
#   JSONL         file log JSON Lines (append)
#   TZS           offset zona waktu, mis. "+0700"
#   NOW           epoch detik saat ini (cadangan bila waktu tak ada di dump)
#   SKIP_ONGOING  1 = lewati notifikasi berjalan (ongoing / foreground service)
#   EXCL          daftar paket yang diabaikan, dipisah spasi

BEGIN {
    # label log, ikut bahasa (LANGCODE = id | en)
    if (LANGCODE == "id") {
        L["app"] = "Aplikasi"; L["title"] = "Judul"; L["conv"] = "Percakapan"; L["text"] = "Teks"
        L["big"] = "Teks lengkap"; L["sub"] = "Sub teks"; L["info"] = "Info"; L["sum"] = "Ringkasan"
        L["lines"] = "Baris"; L["msgs"] = "Pesan"; L["prog"] = "Progres"; L["chan"] = "Channel"
        L["cat"] = "Kategori"; L["imp"] = "Prioritas"; L["created"] = "Dibuat"; L["ongoing"] = "Berjalan"
        L["yes"] = "ya"; L["gsum"] = " (ringkasan grup)"; L["redacted"] = "[disensor sistem]"
    } else {
        L["app"] = "App"; L["title"] = "Title"; L["conv"] = "Conversation"; L["text"] = "Text"
        L["big"] = "Full text"; L["sub"] = "Sub text"; L["info"] = "Info"; L["sum"] = "Summary"
        L["lines"] = "Lines"; L["msgs"] = "Messages"; L["prog"] = "Progress"; L["chan"] = "Channel"
        L["cat"] = "Category"; L["imp"] = "Importance"; L["created"] = "Created"; L["ongoing"] = "Ongoing"
        L["yes"] = "yes"; L["gsum"] = " (group summary)"; L["redacted"] = "[redacted by system]"
    }
    tzo = 0
    if (TZS ~ /^[+-][0-9][0-9][0-9][0-9]$/) {
        tzo = (substr(TZS, 2, 2) * 3600) + (substr(TZS, 4, 2) * 60)
        if (substr(TZS, 1, 1) == "-") tzo = -tzo
    }
    EXCL = " " EXCL " "
    inrec = 0
    nnew = 0
    if (TARGET != "*" && TARGET != "") loadseen(TARGET)
}

# ---------- util ----------
function lead(s,   n) { n = match(s, /[^ ]/); return n ? n - 1 : length(s) }
function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
function repl(s, a, b,   o, i) {
    o = ""
    while ((i = index(s, a)) > 0) { o = o substr(s, 1, i - 1) b; s = substr(s, i + length(a)) }
    return o s
}
function esc(s) {           # escape untuk JSON / file state (satu baris)
    s = repl(s, "\\", "\\\\"); s = repl(s, "\"", "\\\"")
    s = repl(s, "\n", "\\n"); s = repl(s, "\r", "\\r"); s = repl(s, "\t", "\\t")
    gsub(/[\001-\010\013\014\016-\037\177]/, " ", s)
    return s
}
function js(s) { return "\"" esc(s) "\"" }
function fieldval(hdr, name,   i, r) {   # ambil "name=VALUE" dari header (sampai spasi)
    i = index(hdr, " " name "=")
    if (!i) { i = index(hdr, "(" name "="); if (!i) return "" }
    r = substr(hdr, i + length(name) + 2)
    sub(/[ )].*$/, "", r)
    return r
}
function fmt(ms,   s, days, secs, z, era, doe, yoe, y, doy, mp, d, m) {
    s = int(ms / 1000) + tzo
    days = int(s / 86400); secs = s - days * 86400
    if (secs < 0) { secs += 86400; days-- }
    z = days + 719468
    era = int((z >= 0 ? z : z - 146096) / 146097)
    doe = z - era * 146097
    yoe = int((doe - int(doe / 1460) + int(doe / 36524) - int(doe / 146096)) / 365)
    y = yoe + era * 400
    doy = doe - (365 * yoe + int(yoe / 4) - int(yoe / 100))
    mp = int((5 * doy + 2) / 153)
    d = doy - int((153 * mp + 2) / 5) + 1
    m = (mp < 10) ? mp + 3 : mp - 9
    if (m <= 2) y++
    return sprintf("%04d-%02d-%02d %02d:%02d:%02d", y, m, d, int(secs / 3600), int((secs % 3600) / 60), secs % 60)
}
function hexbit(h, bit,   v, i, c) {     # cek bit pada string hex "0x..."
    sub(/^0[xX]/, "", h); v = 0
    for (i = 1; i <= length(h); i++) {
        c = index("0123456789abcdef", tolower(substr(h, i, 1))) - 1
        if (c < 0) break
        v = v * 16 + c
    }
    return int(v / bit) % 2
}
function loadseen(p,   f, line, t) {
    if (p in loaded) return
    loaded[p] = 1
    f = STATE "/" p ".seen"
    while ((getline line < f) > 0) {
        t = index(line, "\t")
        if (t) seen[substr(line, 1, t - 1)] = substr(line, t + 1)
    }
    close(f)
}

# ---------- nilai extras ----------
function decode(v,   n, i, out, parts, k) {
    if (v == "null") return ""
    if (v ~ /^[A-Za-z0-9_$.]+\[\] \([0-9]+\)/) {          # array: CharSequence[] (3) + "[i] ..."
        n = split(v, parts, "\n"); out = ""
        for (i = 2; i <= n; i++) {
            k = parts[i]
            if (k ~ /^ *\[[0-9]+\] /) { sub(/^ *\[[0-9]+\] /, "", k); out = out (out == "" ? "" : "\n") k }
            else out = out "\n" k
        }
        return out
    }
    if (v ~ /^[A-Za-z0-9_$.]+ \[length=[0-9]+\]$/) return L["redacted"]
    if (v ~ /^[A-Za-z0-9_$.]+ \(/ && v ~ /\)$/) { sub(/^[A-Za-z0-9_$.]+ \(/, "", v); return substr(v, 1, length(v) - 1) }
    return v
}
function endextra() {
    if (curk != "" && capture) { ex[curk] = decode(curv); exorder[++nex] = curk }
    curk = ""; curv = ""
}
# ekstrak pesan dari item Bundle MessagingStyle (best effort)
function msgline(b,   s, t, i, j, best, cands, nc, c) {
    s = ""
    i = index(b, "sender=")
    if (i) { t = substr(b, i + 7); j = index(t, ", "); if (!j) j = index(t, "}"); s = j ? substr(t, 1, j - 1) : t }
    i = index(b, "text=")
    if (!i) return b
    t = substr(b, i + 5)
    nc = split(", time=|, sender=|, sender_person=|, type=|, uri=|, extras=|, remote_input_history=|}]|}", cands, "|")
    best = length(t) + 1
    for (c = 1; c <= nc; c++) { j = index(t, cands[c]); if (j && j < best) best = j }
    t = substr(t, 1, best - 1)
    return (s != "" ? s ": " : "") t
}

# ---------- state machine ----------
function startrec(line,   h) {
    endrec()
    inrec = 1; recind = lead(line); hdr = line
    pkg = fieldval(hdr, "pkg")
    key = hdr; i0 = index(key, " key=")
    if (i0) { key = substr(key, i0 + 5); sub(/: Notification\(.*$/, "", key) } else key = ""
    channel = fieldval(hdr, "channel"); category = fieldval(hdr, "category")
    importance = fieldval(hdr, "importance")
    uid = ""; flags = ""; ctime = ""; utime = ""; whenv = ""
    sect = ""; inex = 0; capture = 0; gotex = 0; curk = ""; curv = ""
    nex = 0
    for (h in ex) delete ex[h]
    for (h in exorder) delete exorder[h]
}

function out(label, v,   n, i, parts, s) {
    if (v == "") return
    n = split(v, parts, "\n")
    s = sprintf("%-13s: %s", label, parts[1])
    for (i = 2; i <= n; i++) s = s "\n" sprintf("%-13s  %s", "", parts[i])
    print s >> LOG
}

function endrec(   ongoing, summary, sig, tms, title, text, big, msgs, n, i, parts, m, j, k, first, label, prog) {
    if (!inrec) return
    inrec = 0
    endextra()
    if (pkg == "" || key == "") return
    if (TARGET != "*" && pkg != TARGET) return
    if (index(EXCL, " " pkg " ")) return
    if (key in donekey) return          # duplikat (mis. di "Enqueued Notification List")
    donekey[key] = 1

    ongoing = 0; summary = 0
    if (flags ~ /^0[xX]/) { ongoing = hexbit(flags, 2) || hexbit(flags, 64); summary = hexbit(flags, 512) }
    else { ongoing = (flags ~ /ONGOING_EVENT|FOREGROUND_SERVICE/); summary = (flags ~ /GROUP_SUMMARY/) }

    title = ex["android.title"]; if (ex["android.title.big"] != "") title = ex["android.title.big"]
    text = ex["android.text"]; big = ex["android.bigText"]
    msgs = ""
    if (ex["android.messages"] != "") {
        n = split(ex["android.messages"], parts, "\n")
        for (i = 1; i <= n; i++) msgs = msgs (msgs == "" ? "" : "\n") msgline(parts[i])
    }
    prog = ""
    if (ex["android.progressMax"] + 0 > 0) prog = ex["android.progress"] "/" ex["android.progressMax"]

    loadseen(pkg)
    sig = ctime "|" esc(title "\037" text "\037" big "\037" ex["android.subText"] "\037" ex["android.textLines"] "\037" msgs "\037" ex["android.infoText"] "\037" ex["android.summaryText"])
    if (!(pkg in cur)) cur[pkg] = ""
    if (SKIP_ONGOING == 1 && ongoing) return
    curkeys[pkg, ++ncur[pkg]] = key
    newseen[key] = sig "\t" esc(title)
    if (key in seen) { m = seen[key]; j = index(m, "\t"); if (j) m = substr(m, 1, j - 1); if (m == sig) return }
    if (key in emitted && emitted[key] == sig) return
    emitted[key] = sig

    tms = (utime + 0 > 0) ? utime : ((ctime + 0 > 0) ? ctime : ((whenv + 0 > 0) ? whenv : NOW * 1000))
    nnew++

    # ---- log teks ----
    print "===== " fmt(tms) " | " pkg " | NOTIF" (summary ? L["gsum"] : "") " =====" >> LOG
    out(L["app"], pkg (ex["android.substName"] != "" ? " (" ex["android.substName"] ")" : ""))
    out(L["title"], title)
    out(L["conv"], ex["android.conversationTitle"])
    out(L["text"], text)
    if (big != "" && big != text) out(L["big"], big)
    out(L["sub"], ex["android.subText"])
    out(L["info"], ex["android.infoText"])
    out(L["sum"], ex["android.summaryText"])
    out(L["lines"], ex["android.textLines"])
    out(L["msgs"], msgs)
    out(L["prog"], prog)
    out(L["chan"], channel)
    out(L["cat"], category)
    out(L["imp"], importance)
    if (ctime + 0 > 0 && utime + 0 > 0 && utime != ctime) out(L["created"], fmt(ctime))
    if (ongoing) out(L["ongoing"], L["yes"])
    out("Key", key)
    print "" >> LOG

    # ---- JSONL ----
    first = 1; k = "{"
    for (i = 1; i <= nex; i++) {
        label = exorder[i]
        if (label ~ /(icon|Icon|picture|largeIcon|appInfo|reduced\.images|builderApplicationInfo|tv\.)/) continue
        k = k (first ? "" : ",") js(label) ":" js(ex[label]); first = 0
    }
    k = k "}"
    print "{\"event\":\"posted\",\"time\":" js(fmt(tms)) ",\"time_ms\":" (tms + 0) ",\"pkg\":" js(pkg) \
          ",\"title\":" js(title) ",\"text\":" js(text) ",\"big_text\":" js(big) ",\"messages\":" js(msgs) \
          ",\"channel\":" js(channel) ",\"category\":" js(category) ",\"importance\":" js(importance) \
          ",\"ongoing\":" (ongoing ? "true" : "false") ",\"group_summary\":" (summary ? "true" : "false") \
          ",\"key\":" js(key) ",\"extras\":" k "}" >> JSONL
}

{
    line = $0
    sub(/\r$/, "", line)

    if (line ~ /^ *NotificationRecord\(/) { startrec(line); next }
    if (!inrec) next

    if (inex) {
        ind = lead(line); t = trim(line)
        if (ind == exind && t == "}") { endextra(); inex = 0; next }
        if (ind > exind && ind <= exind + 4 && t ~ /^[A-Za-z0-9_.$:-]+=/) {
            endextra()
            curk = t; sub(/=.*$/, "", curk)
            curv = substr(t, length(curk) + 2)
            next
        }
        if (ind >= exind + 5 && t ~ /^\[[0-9]+\] /) { curv = curv "\n" t; next }
        curv = curv "\n" line          # lanjutan teks multi-baris
        next
    }

    if (trim(line) == "") next
    ind = lead(line)
    if (ind <= recind) { endrec(); next }
    t = trim(line)
    if (t ~ /^notification=/) { sect = "n"; next }
    if (t ~ /^publicNotification=/) { sect = "p"; next }
    if (t ~ /^extras=\{/) {
        inex = 1; exind = ind; capture = (sect == "n" && !gotex); if (capture) gotex = 1
        curk = ""; curv = ""
        next
    }
    if (t ~ /^uid=/ && uid == "") { uid = t; sub(/^uid=/, "", uid); sub(/ .*/, "", uid); next }
    if (t ~ /^flags=/ && flags == "") { flags = t; sub(/^flags=/, "", flags); next }
    if (t ~ /^mCreationTimeMs=/) { ctime = t; sub(/^mCreationTimeMs=/, "", ctime); next }
    if (t ~ /^mUpdateTimeMs=/) { utime = t; sub(/^mUpdateTimeMs=/, "", utime); next }
    if (t ~ /^when=/ && sect == "n" && whenv == "") { whenv = t; sub(/^when=/, "", whenv); sub(/[^0-9].*/, "", whenv); next }
}

END {
    endrec()
    # tulis ulang file state: hanya key yang masih aktif
    if (TARGET != "*" && TARGET != "") cur[TARGET] = ""
    for (p in cur) {
        f = STATE "/" p ".seen.tmp"
        printf "" > f
        for (i = 1; i <= ncur[p]; i++) { k = curkeys[p, i]; print k "\t" newseen[k] > f }
        close(f)
    }
    print nnew
}
