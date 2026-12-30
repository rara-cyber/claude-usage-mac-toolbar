# Claude Usage Bar

<p align="center">
  <img src="claude-bar-app-icon.png" width="128" height="128" alt="Claude Usage Bar icon">
</p>

<p align="center">
  <strong>Track Claude Code usage in your macOS menu bar.</strong><br>
  See session and weekly limits, reset times and warnings.
</p>

<p align="center">
  An independent app maintained by <a href="https://www.sian-agency.online">SIÁN Agency</a> ·
  <a href="mailto:hello@sian-agency.online">Contact support</a>
</p>

<p align="center"><a href="#install">Build from source</a> · <a href="#privacy">How account access works</a></p>

---

![Claude Usage Bar menu showing session and weekly usage, reset times and warning settings](screenshot.png)

## Features

- **Two bars, always visible** — the 5-hour rolling session window on top, the 7-day weekly cap below, drawn as a compact 18×18 menu bar icon
- **Show used or remaining** — flip the whole display between "42% used" and "58% remaining"
- **Warning threshold** — pick the point (70–95%) where the bars turn red, so the warning matches how close to the cap *you* care about
- **Peak hour highlighting** — bars turn violet from 5–11 AM Pacific, with the next change shown in your local time
- **Cached readings** — the menu bar shows the last saved reading, when available, while it requests a new one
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

By default, the app checks usage every 60 seconds and saves each successful reading on your Mac. The bars show used or remaining capacity. Their color follows actual usage. Orange is normal, and red indicates that you reached your warning threshold. If you enable peak-hour highlighting, violet takes priority during that window.

## Install

Install from source on macOS 13 or later. You need Xcode Command Line Tools and an existing [Claude Code](https://claude.ai/claude-code) login. Sign in to Claude Code on this Mac before opening the app.

```bash
git clone --branch fix/no-keychain-prompt-fallback https://github.com/rara-cyber/claude-usage-mac-toolbar.git
cd claude-usage-mac-toolbar
./build.sh
open "dist/Claude Usage Bar.app"
```

The menu bar shows the current session and weekly usage. Choose **Refresh Now** to request an updated reading.

**Signing and privacy.** The build script can select a local certificate to help macOS remember Keychain access across rebuilds. This signature can reveal your name and email. Use `CODESIGN_IDENTITY=- ./build.sh` to sign a local build without a personal certificate. For a SIÁN release, select the organization’s signing identity explicitly and inspect the signed app before sharing it.

## License and attribution

SIÁN Agency maintains this fork of an earlier MIT-licensed menu bar app. The [MIT license](LICENSE) credits the original author and SIÁN OÜ. The app bundle includes the same notice in `Contents/Resources/LICENSE`.

Claude Usage Bar is independent of Anthropic. Anthropic does not sponsor or endorse this project.
