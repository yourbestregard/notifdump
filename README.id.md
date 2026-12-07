# Notification History Dump (notifdump)

[English](README.md) · **Bahasa Indonesia**

Modul root untuk **Magisk, KernelSU, dan APatch** (satu ZIP untuk ketiganya) yang menyimpan riwayat lengkap setiap notifikasi di perangkat Anda: kapan muncul, dari aplikasi apa, judul, isi penuh, pesan chat, channel, serta kapan dan mengapa notifikasi dihapus. Riwayat bisa dilihat, dicari, disortir, dan diekspor lewat WebUI bawaan atau terminal.

<p>
  <img src="docs/history-id.png" width="260" alt="Layar riwayat">
  <img src="docs/settings-en.png" width="260" alt="Layar pengaturan">
  <img src="docs/history-en.png" width="260" alt="Layar riwayat dalam bahasa Inggris">
</p>

## Fitur

- **Isi lengkap:** judul, teks, teks panjang (`bigText`), pesan percakapan, baris teks, sub teks, progres, channel, kategori, prioritas, dan semua extras notifikasi lainnya.
- **Pelacakan penghapusan:** mencatat saat notifikasi diketuk, diusap, dibatalkan aplikasi, ditunda (snooze), dan sebagainya.
- **WebUI:** pencarian (beberapa kata sekaligus, dengan sorotan), filter aplikasi, rentang tanggal, dan jenis, sortir (terbaru, terlama, aplikasi, judul, isi terpanjang, aplikasi tersering), pengelompokan per aplikasi, statistik per aplikasi/jam/alasan dihapus, serta ekspor hasil filter ke `.json` atau `.txt`.
- **Daemon latar yang andal:** berbasis event (membaca event `logcat`, jadi hampir tidak memakan baterai), kebal dari Low Memory Killer (`oom_score_adj -1000`), diawasi watchdog yang menghidupkannya kembali bila mati atau macet, dan mengenali deep sleep sehingga tidak restart tanpa alasan.
- **Dua bahasa:** Indonesia dan Inggris, dipilih otomatis dari bahasa sistem dan bisa diganti lewat WebUI atau terminal.
- **Langsung jalan:** tidak perlu reboot setelah instal atau update.

## Persyaratan

- Android 8.0 (API 26) atau lebih baru
- Magisk 20.4+, KernelSU, atau APatch
- WebUI: sudah bawaan di KernelSU dan APatch. Di Magisk, pakai [WebUI X](https://github.com/MMRLApp/WebUI-X-Portable) atau [MMRL](https://github.com/MMRLApp/MMRL).

## Instalasi

1. Unduh `notifdump-vX.Y.zip` dari [Releases](https://github.com/yourbestregard/notifdump/releases).
2. Flash di Magisk / KernelSU / APatch.
3. Selesai: pencatatan langsung berjalan (reboot juga boleh).

Update: flash ZIP baru di atas yang lama. Riwayat dan config tetap aman. Kalau modul dipasang dari rilis, root manager juga akan menawarkan update secara otomatis.

## Cara pakai

**WebUI:** buka modul dari KernelSU/APatch (atau WebUI X / MMRL di Magisk).

**Tombol Action:** menampilkan status daemon dan notifikasi terbaru, serta (opsional) menyalin riwayat ke `/sdcard/Download`.

**Terminal** (sebagai root):

```sh
su -c notifhist                     # 20 notifikasi terakhir
su -c notifhist -n 50               # 50 terakhir
su -c notifhist -p com.whatsapp     # hanya satu aplikasi
su -c notifhist -s "rapat" -t       # cari kata, hanya hari ini
su -c notifhist -f                  # pantau langsung
su -c notifhist apps                # jumlah notifikasi per aplikasi
su -c notifhist export              # salin riwayat ke /sdcard/Download
su -c notifhist status              # status daemon
su -c notifhist start|stop|restart
su -c notifhist lang auto|id|en     # ganti bahasa
su -c notifhist clear               # hapus seluruh riwayat
```

## Konfigurasi

Disimpan di `/data/adb/notifdump/config.conf`. Semua opsi juga bisa diubah lewat WebUI → Pengaturan.

| Opsi | Default | Arti |
|---|---|---|
| `UI_LANG` | `auto` | `auto` = ikuti bahasa sistem, `id` = Indonesia, `en` = Inggris |
| `SKIP_ONGOING` | `1` | Lewati notifikasi berjalan (musik, progres unduhan, layanan latar) |
| `LOG_CANCEL` | `1` | Catat juga saat notifikasi dihapus, beserta alasannya |
| `EXCLUDE` | *(kosong)* | Paket yang diabaikan, dipisah spasi |
| `MAX_KB` | `20480` | Ukuran maksimum `history.log` sebelum dirotasi |
| `DELAY` | `1` | Detik tunggu sebelum isi notifikasi baru diambil |
| `ACTION_SHOW` | `15` | Jumlah notifikasi yang ditampilkan tombol Action |
| `ACTION_EXPORT` | `1` | Tombol Action sekaligus menyalin riwayat ke `/sdcard/Download` |

## Lokasi data

| Path | Isi |
|---|---|
| `/data/adb/notifdump/history.log` | Riwayat yang mudah dibaca |
| `/data/adb/notifdump/history.jsonl` | Riwayat yang sama, satu objek JSON per baris (untuk skrip/alat lain) |
| `/data/adb/notifdump/daemon.log` | Catatan diagnostik daemon dan watchdog |
| `/data/adb/notifdump/config.conf` | Konfigurasi |

## Cara kerja

Daemon memantau `logcat -b events` untuk event `notification_enqueue` / `notification_canceled`. Saat notifikasi muncul, data lengkapnya diambil dari `dumpsys notification --noredact` lalu diurai dengan `awk`. Setiap notifikasi dicatat sekali per perubahan isi, jadi pembaruan (misalnya pesan chat baru di notifikasi yang sama) tetap tercatat tanpa duplikat.

## Keterbatasan

- **Teks hanya selengkap yang dikirim aplikasinya.** Sebagian aplikasi hanya menaruh pratinjau singkat di notifikasi (misalnya diakhiri "…"). Kalau teks lengkapnya tidak pernah sampai ke sistem notifikasi, tidak ada modul yang bisa mencatatnya.
- Notifikasi yang muncul lalu hilang dalam waktu kurang dari sekitar 1 detik (`DELAY`) bisa terlewat.
- Nama aplikasi (bukan nama paket) hanya tampil bila root manager mendukung API info paket (misalnya KernelSU versi baru).

## Privasi

Riwayat berisi **isi lengkap notifikasi Anda**: pesan, kode OTP, email. Data disimpan di `/data/adb/notifdump`, yang hanya bisa dibaca root. File ekspor di `/sdcard/Download` **bisa dibaca aplikasi lain** yang punya izin penyimpanan; set `ACTION_EXPORT=0` kalau tombol Action tidak perlu mengekspor, dan hapus file ekspor yang sudah tidak dipakai.

## Uninstall

Hapus modul di root manager. Riwayat sengaja tidak ikut terhapus; untuk menghapusnya juga:

```sh
su -c rm -rf /data/adb/notifdump
```

## Build

```sh
./build.sh        # -> out/notifdump-<versi>.zip
```

Rilis dibuat otomatis oleh GitHub Actions setiap kali tag seperti `v1.5` di-push (lihat [`.github/workflows/release.yml`](.github/workflows/release.yml)).

Untuk merilis versi baru:

1. Naikkan `version` dan `versionCode` di `module/module.prop`.
2. Perbarui `update.json` dengan version, versionCode, dan nama ZIP yang sama (file ini dibaca root manager untuk menawarkan update).
3. Tambahkan perubahan ke `CHANGELOG.md`.
4. Commit dan push, lalu push tag yang sama dengan versinya: `git tag v1.5 && git push origin v1.5`.

## Lisensi

[MIT](LICENSE)
