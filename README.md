# Claude Usage Bar

<p align="center">
  <img src="claude-bar-app-icon.png" width="128" height="128" alt="Claude Usage Bar icon">
</p>

<p align="center">
  <strong>Track Claude Code usage in your macOS menu bar.</strong><br>
  See session and weekly limits, reset times and warnings.
</p>

<p align="center"><a href="#install">Build from source</a> · <a href="#privacy">How account access works</a></p>

---

![Screenshot](screenshot.png)

## Features

- **Two bars, always visible** — the 5-hour rolling session window on top, the 7-day weekly cap below, drawn as a compact 18×18 menu bar icon
- **Show used or remaining** — flip the whole display between "42% used" and "58% remaining"
- **Warning threshold** — pick the point (70–95%) where the bars turn red, so the warning matches how close to the cap *you* care about
- **Peak hour highlighting** — bars turn violet during Anthropic's heaviest-load window (5–11 AM Pacific), shown on your local clock
- **Instant cold start** — the last reading is persisted and drawn immediately, so the icon is never blank while the first request is in flight
- **Launch at Login** — one-click toggle
- **About & FAQ** — built-in help window

## Privacy

The app uses your existing Claude Code login. It reads the OAuth token from macOS Keychain and sends authenticated usage requests to Anthropic. No separate API key is required.

Usage history stays in `~/Library/Application Support/ClaudeUsageBar/`. The app prunes snapshots older than seven days and does not send analytics.

## Menu Options

| Option | Description |
|--------|-------------|
| **Session / Weekly** | The two usage bars, each with its reset countdown |
| **Peak hours** | Whether the 5–11 AM Pacific window is active, and when it next flips |
| **Highlight Peak Hours** | Toggle the violet peak-hour coloring |
| **Show Used / Show Remaining** | Flip between "42% used" and "58% remaining" |
| **Warning Threshold** | 70 / 75 / 80 / 85 / 90 / 95% — where the bars turn red (default 85%) |
| **Refresh Now** | Force an immediate poll (`⌘R`) |
| **About & FAQ** | Built-in help window |
| **Launch at Login** | Start automatically at login |

## How It Works

The app polls the usage API every 60 seconds and records a snapshot locally. If the API errors
three times in a row it backs off to every 5 minutes until the next success. The bar color
reflects your actual usage severity — orange normally, red at or above your warning threshold,
violet during peak hours — while the bar *length* follows whichever metric you chose to display.

## Install

Build from source on macOS 13 or later with Xcode Command Line Tools installed. Sign in to [Claude Code](https://claude.ai/claude-code) first. The app needs access to the Claude Code credential in macOS Keychain to check your usage.

```bash
git clone https://github.com/rara-cyber/claude-usage-mac-toolbar.git
cd claude-usage-mac-toolbar
./build.sh
open "dist/Claude Usage Bar.app"
```

The menu bar shows the current session and weekly usage. Choose **Refresh Now** to request an updated reading.

## License

MIT. This is a fork of an earlier MIT-licensed menu bar app, substantially rewritten; see
[LICENSE](LICENSE) for the full notice and both copyright holders.

## Disclaimer

This app is **not affiliated with, endorsed by, or associated with Anthropic** in any way. It is an independent utility made from developer to developer.

---

Built by [SIÁN Agency](https://www.sian-agency.online) — minimal, modern, purposeful tools for people who ship.
