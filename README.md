# Notification History Dump (notifdump)

**English** · [Bahasa Indonesia](README.id.md)

A root module for **Magisk, KernelSU and APatch** (one ZIP for all three) that keeps a full history of every notification shown on your device: when it arrived, which app sent it, the title, the full text, chat messages, channel, and when and why it was removed. Browse, search, sort and export the history from a built-in WebUI or from the terminal.

<p>
  <img src="docs/history-en.png" width="260" alt="History screen">
  <img src="docs/settings-en.png" width="260" alt="Settings screen">
  <img src="docs/history-id.png" width="260" alt="History screen in Indonesian">
</p>

## Features

- **Full content:** title, text, expanded text (`bigText`), conversation messages, text lines, sub text, progress, channel, category, importance, and all other notification extras.
- **Removal tracking:** logs when a notification is tapped, swiped away, cancelled by the app, snoozed, and so on.
- **WebUI:** search (multi-word, highlighted), filter by app, date range and type, sort (newest, oldest, app, title, longest text, busiest app), group by app, per-app/hourly/removal-reason stats, and export of the filtered result to `.json` or `.txt`.
- **Reliable background daemon:** event-driven (reads `logcat` events, so it uses almost no battery), protected from the Low Memory Killer (`oom_score_adj -1000`), supervised by a watchdog that restarts it if it dies or hangs, and aware of deep sleep so it doesn't restart for no reason.
- **Two languages:** Indonesian and English, picked automatically from the system language and changeable in the WebUI or the terminal.
- **Starts right away:** no reboot needed after installing or updating.

## Requirements

- Android 8.0 (API 26) or newer
- Magisk 20.4+, KernelSU, or APatch
- WebUI: built into KernelSU and APatch. On Magisk, use [WebUI X](https://github.com/MMRLApp/WebUI-X-Portable) or [MMRL](https://github.com/MMRLApp/MMRL).

## Installation

1. Download `notifdump-vX.Y.zip` from [Releases](https://github.com/yourbestregard/notifdump/releases).
2. Flash it in Magisk / KernelSU / APatch.
3. Done: recording starts immediately (a reboot also works).

Updating: flash the new ZIP over the old one. Your history and config are kept. If the module was installed from a release, the root manager also offers updates automatically.

## Usage

**WebUI:** open the module from KernelSU/APatch (or WebUI X / MMRL on Magisk).

**Action button:** shows the daemon status and the latest notifications, and (optionally) copies the history to `/sdcard/Download`.

**Terminal** (as root):

```sh
su -c notifhist                     # last 20 notifications
su -c notifhist -n 50               # last 50
su -c notifhist -p com.whatsapp     # only one app
su -c notifhist -s "meeting" -t     # search, today only
su -c notifhist -f                  # follow live
su -c notifhist apps                # notification count per app
su -c notifhist export              # copy history to /sdcard/Download
su -c notifhist status              # daemon status
su -c notifhist start|stop|restart
su -c notifhist lang auto|id|en     # change language
su -c notifhist clear               # delete all history
```

## Configuration

Stored in `/data/adb/notifdump/config.conf`. Every option can also be changed from the WebUI → Settings.

| Option | Default | Meaning |
|---|---|---|
| `UI_LANG` | `auto` | `auto` = follow system language, `id` = Indonesian, `en` = English |
| `SKIP_ONGOING` | `1` | Skip ongoing notifications (music, download progress, background services) |
| `LOG_CANCEL` | `1` | Also log when a notification is removed, with the reason |
| `EXCLUDE` | *(empty)* | Packages to ignore, separated by spaces |
| `MAX_KB` | `20480` | Max `history.log` size before it is rotated |
| `DELAY` | `1` | Seconds to wait before reading a new notification |
| `ACTION_SHOW` | `15` | Notifications shown by the Action button |
| `ACTION_EXPORT` | `1` | Action button also copies the history to `/sdcard/Download` |

## Where the data lives

| Path | Contents |
|---|---|
| `/data/adb/notifdump/history.log` | Human-readable history |
| `/data/adb/notifdump/history.jsonl` | Same history, one JSON object per line (for scripts/tools) |
| `/data/adb/notifdump/daemon.log` | Daemon and watchdog diagnostics |
| `/data/adb/notifdump/config.conf` | Configuration |

## How it works

The daemon follows `logcat -b events` for `notification_enqueue` / `notification_canceled` events. When a notification is posted, it reads the full record from `dumpsys notification --noredact` and parses it with `awk`. Each notification is logged once per content change, so updates (such as a new chat message in the same notification) are recorded too, without duplicates.

## Limitations

- **Text is only as complete as the app sends it.** Some apps put just a shortened preview in the notification (for example ending in "…"). If the full text never reaches the notification system, no module can record it.
- Notifications that appear and disappear in less than about 1 second (the `DELAY`) can be missed.
- App names (instead of package names) are shown only when the root manager supports the package-info API (e.g. recent KernelSU).

## Privacy

The history contains the **full content of your notifications**: messages, OTP codes, emails. It is stored in `/data/adb/notifdump`, which only root can read. Exported files in `/sdcard/Download` **can be read by other apps** with storage permission; set `ACTION_EXPORT=0` if you don't want the Action button to export, and delete exports you no longer need.

## Uninstall

Remove the module in your root manager. The history is intentionally kept; to delete it as well:

```sh
su -c rm -rf /data/adb/notifdump
```

## Building

```sh
./build.sh        # -> out/notifdump-<version>.zip
```

Releases are built automatically by GitHub Actions when a tag such as `v1.5` is pushed (see [`.github/workflows/release.yml`](.github/workflows/release.yml)).

To publish a new version:

1. Bump `version` and `versionCode` in `module/module.prop`.
2. Update `update.json` with the same version, versionCode and ZIP name (root managers read this file to offer updates).
3. Add the changes to `CHANGELOG.md`.
4. Commit and push, then push a tag that matches the version: `git tag v1.5 && git push origin v1.5`.

## License

[MIT](LICENSE)
