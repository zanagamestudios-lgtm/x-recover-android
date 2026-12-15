# Third-party notices

X Recover Android itself is licensed under the PolyForm Noncommercial License 1.0.0 (see `LICENSE.md`).
That license covers only the code in this repository. The components below keep their own licenses.

The Git repository contains **no third-party binaries**. The build scripts in `tools/` download them from
their official sources, and the Windows build/installer places them next to the app:

| Component | Version | License | Where it comes from | Where it is in the app |
|---|---|---|---|---|
| **adb** (Android SDK Platform-Tools) | 37.0.1 | Apache License 2.0 (+ notices of its own dependencies) | Android SDK, copied by `tools/fetch_adb.ps1` | `adb\` — full notice in `adb\NOTICE.txt` |
| **scrcpy-server** | 5.0.1 | Apache License 2.0 — © 2018 Genymobile, © 2018-2026 Romain Vimont | [Genymobile/scrcpy](https://github.com/Genymobile/scrcpy) release, `tools/fetch_scrcpy.ps1` (SHA-256 checked) | `scrcpy\scrcpy-server`, license in `scrcpy\LICENSE.txt` |
| **FFmpeg** (`avcodec-63.dll`, `avutil-61.dll`, `swresample-7.dll`) | 9.0.2 | GNU LGPL 2.1 or later | Prebuilt by the scrcpy project, taken from the same scrcpy 5.0.1 release | `scrcpy\*.dll`, license in `licenses\FFmpeg-LGPL-2.1.txt` |
| **dav1d** (built into `avcodec-63.dll`) | — | BSD 2-Clause — © 2018-2025 VideoLAN and dav1d authors | Part of the scrcpy FFmpeg build | license in `licenses\dav1d-BSD-2-Clause.txt` |
| **Flutter engine and Dart packages** (fluent_ui, path, ffi, win32, …) | see `pubspec.lock` | BSD 3-Clause and others | pub.dev / Flutter SDK | collected automatically by Flutter in `data\flutter_assets\NOTICES.Z` |

## FFmpeg (LGPL)

- The FFmpeg libraries are used **unmodified** and **dynamically linked** (loaded at run time through Dart FFI).
  You can replace the three DLLs with your own compatible build.
- The FFmpeg build reports itself as `LGPL version 2.1 or later`. It was configured by scrcpy with only the
  H.264 / H.265 / AV1 decoders enabled (`--disable-everything`, no `--enable-gpl`, no `--enable-nonfree`).
- Source code: FFmpeg 9.0.2 from <https://ffmpeg.org/download.html> (release archives at
  <https://ffmpeg.org/releases/>). The exact build script scrcpy uses is in the scrcpy repository
  (`app/deps/ffmpeg.sh`, tag `v5.0.1`).
- FFmpeg is a trademark of Fabrice Bellard. This project is not affiliated with FFmpeg.

## Trademarks

Android is a trademark of Google LLC. Windows is a trademark of Microsoft Corporation. Brand and app names
shown in the screenshots (Samsung Galaxy, Google Pixel, OnePlus, WhatsApp, Telegram, …) belong to their
owners; the screenshots use made-up demo data. This project is not affiliated with or endorsed by any of them.
