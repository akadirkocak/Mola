<p align="center">
  <img src="docs/hero.jpg" alt="Mola: rest your eyes, get moving. A native break reminder for the macOS menu bar.">
</p>

<p align="center">
  <a href="https://github.com/akadirkocak/Mola/releases/latest"><img src="https://img.shields.io/github/v/release/akadirkocak/Mola?label=download&color=5b4bff" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-111111?logo=apple&logoColor=white" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon%20%2B%20Intel-universal-555555" alt="Universal: Apple silicon and Intel">
  <img src="https://img.shields.io/badge/languages-EN%20%C2%B7%20DE%20%C2%B7%20TR-2ea44f" alt="English, German, Turkish">
  <img src="https://img.shields.io/badge/price-free-2ea44f" alt="Free">
</p>

<p align="center">
  <a href="https://github.com/akadirkocak/Mola/releases/latest"><b>Download Mola for macOS</b></a>
</p>

---

Hours at a desk go by without a pause. Mola sits in your menu bar, counts down to your next break and reminds you: every 20 minutes to rest your eyes, every 50 minutes to stand up and move. Then it gets out of your way. "Mola" is Turkish for "break".

## Features

| | |
| --- | --- |
| **Menu bar countdown**<br>The icon shows the time until your next break. One click opens a panel with progress for each break, pause options and today's numbers. | **Breaks your way**<br>Eye break every 20 minutes for 20 seconds, movement break every 50 minutes for 5 minutes. Change either one, or add your own, such as "drink water". |
| **A heads-up, not a surprise**<br>A small notice appears 30 seconds before each break. Skip, snooze for 5 or 10 minutes, or finish early. Strict mode removes all three. | **Something to do**<br>Each break suggests a different exercise for your eyes or your body, from a list you can edit. |
| **Knows when you are away**<br>Idle time counts as a break. Timers stop while the screen is locked or the Mac sleeps, and reminders can be limited to your working hours. | **Statistics and streak**<br>Breaks taken, skipped and snoozed today, a chart of the last 7 days and your streak of consecutive days. |
| **Three languages**<br>English, German and Turkish. Mola follows the system language. | **Native and light**<br>Written in SwiftUI. Light and dark mode, and a "reduce animations" switch that also respects the system setting. |

## Three ways to be reminded

<p align="center">
  <img src="docs/reminders.jpg" alt="Banner, popup and full-screen reminders">
</p>

Choose a style for each break type: a banner that stays out of the way, a compact popup, or a full-screen overlay when you really want to stop.

## Settings and statistics

<p align="center">
  <img src="docs/settings-breaks.png" width="49%" alt="Break settings">
  <img src="docs/settings-statistics.png" width="49%" alt="Statistics">
</p>

## Install

1. Download `Mola-1.0.dmg` from the [latest release](https://github.com/akadirkocak/Mola/releases/latest).
2. Open the DMG and drag **Mola** onto **Applications**.
3. Open Mola from Applications. macOS blocks it the first time, because the app is not notarized by Apple.
4. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. This is needed only once.

Mola then appears in the menu bar. To start it automatically, turn on **Launch at login** under Settings → System.

**Requirements:** macOS 26 or later, on an Apple silicon or Intel Mac.

## Privacy

Mola does not connect to the internet and collects no data. Settings and statistics stay on your Mac. Idle detection only reads how long ago the mouse or keyboard was last used; it never sees what you type.

## Uninstall

Quit Mola, then delete it from Applications. Settings are stored under the identifier `app.mola.Mola`, statistics in `~/Library/Application Support/Mola`.

## Build from source

<details>
<summary>Requirements, commands and project layout</summary>

<br>

You need Xcode (developed with Xcode 27.2) and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
Scripts/build.sh      # Debug build: build/Build/Products/Debug/Mola.app
Scripts/install.sh    # Release build, copied to /Applications and launched
Scripts/package.sh    # Universal DMG: build/dist/Mola-<version>.dmg
```

The build number is the number of commits at build time.

```sh
build/Build/Products/Debug/Mola.app/Contents/MacOS/Mola --selftest          # scheduler tests with a fake clock
build/Build/Products/Debug/Mola.app/Contents/MacOS/Mola --snapshot <dir>    # render the views to PNG
Scripts/check_strings.py                                                    # find missing translations
```

| Folder | Contents |
| --- | --- |
| `Mola/App` | App entry point, shared state, debug tools |
| `Mola/Model` | Break types, exercises, settings, defaults |
| `Mola/Engine` | Scheduler, lock/sleep/idle monitor, sounds, login item |
| `Mola/Store` | Settings (UserDefaults) and statistics (JSON file) |
| `Mola/UI` | Menu bar panel, break windows, settings, theme |
| `Mola/Resources` | String Catalog (tr, de, en) and app icon |

The images on this page are produced by the app itself:
`Mola --sandbox --showcase <dir> -AppleLanguages "(en)"`.

</details>

## Terms

Mola is free to download and use, and you may read the source and build it for yourself. Modified versions and redistribution are not allowed, and code contributions are not accepted at this time. See [LICENSE.md](LICENSE.md).

---

<p align="center">Developed by <a href="https://github.com/akadirkocak">Abdulkadir Kocak</a></p>
