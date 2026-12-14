<p align="center">
  <img src="docs/icon.png" width="128" alt="Mola icon">
</p>

<h1 align="center">Mola</h1>

<p align="center">
  A small, native macOS menu bar app that reminds you to rest your eyes and get moving.<br>
  <sub>"Mola" is Turkish for "break".</sub>
</p>

<p align="center">
  <img src="docs/menu.png" width="250" alt="Menu bar panel">
  &nbsp;&nbsp;
  <img src="docs/popup.png" width="285" alt="Break popup">
</p>

<p align="center">
  <img src="docs/overlay.jpg" width="640" alt="Full-screen break">
</p>

## What it does

- **Lives in the menu bar.** The icon shows the time until your next break. The panel has a big "take a break now" button, per-break progress, pause options (30 min, 1 hour, until tomorrow) and today's numbers.
- **Two breaks out of the box, both fully adjustable.**
  - Eye break: every 20 minutes for 20 seconds (the 20-20-20 rule).
  - Movement break: every 50 minutes for 5 minutes.
  - Add your own, for example "drink water".
- **Three ways to remind you:** a small banner, a compact popup, or a blurred full-screen overlay.
- **A heads-up before each break**, plus Skip, Snooze (5 or 10 minutes) and Done. Optional strict mode removes all three.
- **A different exercise suggestion each time**, from a list you can edit.
- **Stays out of the way.** Idle time counts as a break, timers stop while the screen is locked or the Mac sleeps, and reminders can be limited to your working hours.
- **Statistics:** breaks taken, skipped and snoozed today, a 7-day chart and your streak.
- **Turkish, German and English.** Follows the system language; other languages fall back to English.
- Light and dark mode, and a "reduce animations" switch that also respects the system setting.

<p align="center">
  <img src="docs/warning.png" width="390" alt="Break coming up">
  <br>
  <img src="docs/banner.png" width="420" alt="Banner break">
</p>

## Requirements

- macOS 26 or later
- To build: Xcode (developed with Xcode 27.2) and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Build and install

```sh
Scripts/build.sh      # Debug build: build/Build/Products/Debug/Mola.app
Scripts/install.sh    # Release build, copied to /Applications and launched
Scripts/package.sh    # Universal DMG: build/dist/Mola-<version>.dmg
```

The build number is the number of commits at build time.

### Giving it to someone else

Builds are signed locally and are not notarized by Apple. On another Mac the first launch is blocked; the recipient has to allow it once under **System Settings → Privacy & Security → Open Anyway**.

## Development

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

The screenshots on this page are rendered by `--snapshot`, so the glass blur behind the panels is not visible in them.

---

<p align="center">Developed by <a href="https://github.com/akadirkocak">Abdulkadir Kocak</a></p>
