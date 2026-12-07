# Changelog

## v1.4
- Indonesian and English language support, picked automatically from the system language (`id`/`in` → Indonesian, anything else → English).
- Language can be changed in WebUI → Settings, with `notifhist lang auto|id|en`, or with `UI_LANG` in the config.
- WebUI, installer messages, module description, `notifhist` output, log labels and removal/restart reasons all follow the selected language.
- Search finds removal reasons in both languages.

## v1.3
- Fixed false "daemon hung" restarts after the device woke from deep sleep.
- Restarting the daemon no longer logs active notifications a second time.
- WebUI loads history in batches (100 entries per request, newest first) with progress, so large histories no longer stall.
- New "100 latest entries" option; changing the limit reloads immediately.
- Control characters in notification text no longer break the JSON history.

## v1.2
- Daemon and watchdog protected from the Low Memory Killer (`oom_score_adj -1000`).
- Watchdog that restarts the daemon if it dies or stops responding; the daemon relaunches the watchdog too.
- Heartbeat that proves the main loop is still processing events.
- Starts immediately after install/update, no reboot needed.
- Stricter PID checks; WebUI health panel with heartbeat, watchdog, anti-LMK and restart history.

## v1.1
- WebUI: search, filters, sorting, grouping by app, stats, settings and export.

## v1.0
- First release: records notifications (time, app, title, full text, messages, channel) and removals to `history.log` and `history.jsonl`; `notifhist` terminal command and Action button.
