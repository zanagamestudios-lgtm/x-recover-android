<p align="center">
  <img src="assets/logo.png" width="96" alt="X Recover Android logo">
</p>

<h1 align="center">X Recover Android</h1>

<p align="center">
  Back up an Android phone to your Windows PC over USB — photos, videos and apps — and control the phone from your desktop.
</p>

<p align="center">
  <b>English</b> · <a href="docs/README.tr.md">Türkçe</a> · <a href="docs/README.ku.md">Kurdî (Kurmancî)</a>
</p>

<p align="center">
  <a href="https://github.com/zanagamestudios-lgtm/x-recover-android/releases/latest"><b>⬇ Download for Windows</b></a>
</p>

![Overview](docs/screenshots/en-overview.png)

## Features

- **Device panel** — model, Android version, security patch, storage, battery level, health and temperature, RAM.
  A step-by-step guide helps you turn on USB debugging.
- **Photo and video backup** that keeps the phone's own structure:
  - `Photos/All` — every photo and video in one place, with the original dates;
  - `Photos/Albums/<album>` — one folder per album (NTFS hard links, so no extra disk space);
  - `Photos/Media Types/…` — Videos, Screenshots, Screen Recordings, Favorites, Animated (GIF).
- **Incremental and fast** — only new files are copied; several `adb pull` transfers run in parallel.
  The PC does not go to sleep while a backup is running.
- **Browse backups** in the built-in gallery or in your web browser (`index.html`, `Photos/Photos.html`).
- **Apps** — list installed apps with their app/data/cache sizes and back up their APK files (split APKs included).
- **Restore** — send albums back to the phone (`Pictures/X Recover/<album>`, shown in the Gallery with their
  original dates) and reinstall apps from their APKs. App data is not included.
- **Live screen** (scrcpy) — see and control the phone with mouse and keyboard, use Back / Home / Recents,
  volume and power, take screenshots and record the screen. The live view can be popped out into its own
  resizable window and brought back with `Ctrl+Shift+L`.
- **Three languages** — English, Türkçe and Kurdî (Kurmancî). Change the language at any time at the bottom of
  the sidebar. Backup folder names follow the language used when a phone is backed up for the first time;
  older backups keep working.
- **Light and dark theme**, following Windows.

## Screenshots

| Apps | Backup in progress |
|---|---|
| ![Apps](docs/screenshots/en-apps.png) | ![Backup in progress](docs/screenshots/en-progress.png) |
| **Back up** | **My Backups** |
| ![Back up](docs/screenshots/en-backup.png) | ![My Backups](docs/screenshots/en-library.png) |

All screenshots use made-up demo data (see [Demo mode](#demo-mode)).

## Requirements

- Windows 10 or 11, 64-bit.
- An Android phone with **USB debugging** turned on (Settings → About phone → tap *Build number* 7 times →
  Developer options → USB debugging). Accept the “Allow USB debugging?” prompt on the phone.
- A USB data cable. A USB 3 port and cable are much faster than USB 2.

## Install

Download `XRecoverAndroid-<version>-Setup.exe` from [Releases](https://github.com/zanagamestudios-lgtm/x-recover-android/releases/latest)
and run it. It installs for the current user and does not need administrator rights.
`adb`, the scrcpy server and the FFmpeg decoder are included; nothing else needs to be installed.

> The installer is not code-signed, so Windows SmartScreen may show a warning. Choose *More info → Run anyway*.

## Build from source

Requirements: [Flutter](https://docs.flutter.dev/get-started/install/windows) (stable channel), Visual Studio 2022
Build Tools with *Desktop development with C++*, and Android SDK Platform-Tools (for `adb`).
No Flutter plugins are used, so Windows Developer Mode is not needed.

```powershell
git clone https://github.com/zanagamestudios-lgtm/x-recover-android.git
cd x-recover-android
powershell -File tools\fetch_adb.ps1      # copies adb from your Android SDK to windows\adb
powershell -File tools\fetch_scrcpy.ps1   # downloads scrcpy 5.0.1 (SHA-256 checked) to windows\scrcpy
flutter test
flutter build windows --release           # → build\windows\x64\runner\Release
```

`fetch_adb.ps1` looks for the SDK in `%ANDROID_HOME%`, `%ANDROID_SDK_ROOT%`, `%LOCALAPPDATA%\Android\Sdk` and
`%USERPROFILE%\Android\Sdk`, or takes `-Source <platform-tools folder>`.

Installer ([Inno Setup 6](https://jrsoftware.org/isinfo.php)):

```powershell
ISCC installer\XRecoverAndroid.iss        # → dist\XRecoverAndroid-<version>-Setup.exe
```

The `macos/` folder is the standard Flutter macOS project. The code has some macOS paths, but the macOS build is
**not tested** and no macOS release is provided.

## Demo mode

Demo mode shows the app with made-up data. It does not connect to a phone and does not read or change your
settings or files. The screenshots in this README were made with it.

```powershell
XRecoverAndroid.exe --demo --page=overview --theme=dark --lang=en --phone=tools\demo\phone-en.png
```

| Option | Values |
|---|---|
| `--page` | `overview`, `apps`, `backup`, `progress`, `library`, `restore` |
| `--theme` | `dark`, `light` |
| `--lang` | `en`, `tr`, `ku` |
| `--phone` | a PNG shown as the phone screen (`python tools\demo\make_phone.py en` draws one) |
| `--shot` | save a PNG of the window to this path after 2.5 s, then exit |

## Privacy

- Everything stays on your computer. The app has **no telemetry, no account, no ads and no internet access**.
  It only talks to the phone through `adb`, and to the scrcpy server over the local loopback address (`127.0.0.1`).
- Backups are written only to the folder you choose. Screenshots and screen recordings go to
  `%USERPROFILE%\Pictures\X Recover`.
- Settings (backup folder, language, auto-backup on connect) are stored in
  `%APPDATA%\X Recover Android\settings.json`.
- Each backup has a small `.xrecover\meta.json` with the phone model, Android version and serial number, so that
  backups of different phones can be told apart. It stays in your backup folder.

## Project structure

```
lib/
  main.dart             app entry point, main window and pop-out live window
  l10n.dart, l10n/      translations (English, Turkish, Kurdish) and number/date formatting
  services/             adb, media and APK backup, restore, scrcpy client, FFmpeg decoder (FFI), settings
  ui/                   pages (overview, apps, backup, my backups, restore, gallery) and shared widgets
  demo.dart             demo mode
windows/runner/         Win32 runner (adds the pop-out live window)
installer/              Inno Setup script
tools/                  scripts that fetch adb and scrcpy, demo phone image generator
test/                   unit tests (parsing, translations, decoder)
```

## Contributing

Bug reports, translation fixes and pull requests are welcome. For larger changes, please open an
[issue](https://github.com/zanagamestudios-lgtm/x-recover-android/issues) first.
Run `flutter analyze` and `flutter test` before sending a pull request; `test/l10n_test.dart` checks that every
visible text has an English and a Kurdish translation.

## License

Copyright © 2026 Zana Game Studios.

X Recover Android is released under the **[PolyForm Noncommercial License 1.0.0](LICENSE.md)**.

- ✅ You may use, copy, change and share it for any **noncommercial** purpose: personal use, study, research,
  hobby projects, and use by charities, schools, public research, health and government organizations.
- ❌ **Commercial use is not allowed**, for example selling it, putting it in a paid product or service, or using
  it to make money in a business. For a commercial license, please open an issue.
- When you share it, include the license and the `Required Notice` line from `LICENSE.md`.

Because commercial use is restricted, this is a *source-available* license, not an OSI-approved “open source”
license.

The bundled third-party components (adb, scrcpy-server, FFmpeg, dav1d, Flutter) keep their own licenses; see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Android is a trademark of Google LLC. This project is not
affiliated with Google, Genymobile or any phone maker.
