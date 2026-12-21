> **Tidespeed** (codename: seaspeed) is a fork of [Gopeed](https://github.com/GopeedLab/gopeed) by GopeedLab, with a cleaned-up Japanese UI, a refreshed theme, and stronger download defaults. The original Gopeed credit and GPL-3.0 license remain below. The Tidespeed name and icon are not covered by the GPL-3.0 license; please do not use them for other products or distributions without permission. Redistributions must preserve the attribution notice in [NOTICE.md](NOTICE.md).

Homepage: https://tidespeed.pages.dev

# [![](_docs/img/banner.svg)](https://github.com/seasea1010/TideSpeed)

[![Test Status](https://github.com/seasea1010/TideSpeed/workflows/test/badge.svg)](https://github.com/seasea1010/TideSpeed/actions?query=workflow%3Atest)
[![Release](https://img.shields.io/github/release/seasea1010/TideSpeed.svg)](https://github.com/seasea1010/TideSpeed/releases)
[![Download](https://img.shields.io/github/downloads/seasea1010/TideSpeed/total.svg)](https://github.com/seasea1010/TideSpeed/releases)

[Download](https://github.com/seasea1010/TideSpeed/releases)&nbsp;|&ensp;**English**&nbsp;· [中文](/README_zh-CN.md)&nbsp;· [日本語](/README_ja-JP.md)&nbsp;· [正體中文](/README_zh-TW.md)&nbsp;· [Tiếng&nbsp;Việt](/README_vi-VN.md)

## 🚀 Introduction

**Tidespeed is a modern, high-speed download manager for desktop and mobile.** It’s free and open source, with support for **HTTP, FTP, HLS, BitTorrent files, magnet links, and ed2k**.

## ✨ Features

- ⚡ **High-speed downloads** — combine concurrent tasks, multi-connection HTTP transfers, and peer-to-peer BitTorrent downloads to make the most of your bandwidth.
- 🧲 **Multiple protocols** — download via HTTP/HTTPS, FTP/FTPS/FTPES, HLS, BitTorrent, magnet links, and ed2k. FTP supports files and directories. HLS downloads merge on-demand `.m3u8` segments into a single playable file.
- 🌱 **Full-featured BitTorrent** — use DHT peer discovery, uTP transport, Web Seeds, selective file downloads, tracker management (including WebTorrent trackers), peer and piece statistics, and ratio- or time-based seeding limits.
- 📋 **Flexible task management** — pause, resume, retry, run batch operations, search, filter by status, organize with categories, and recover tasks after a restart.
- 🪶 **Lightweight native experience** — the main interface is rendered natively with Flutter. No Electron. No WebView shell. Enjoy a smaller footprint, lower overhead, and responsive performance.
- 💻 **Cross-platform** — available for Windows, macOS, Linux, Android, and iOS.
- 🎨 **Customizable appearance** — follow your system theme or choose light or dark mode, with eight accent colors.
- 📐 **Responsive interface** — task lists, navigation, settings, and detail views adapt to phones, tablets, and resizable desktop windows.
- 🗣️ **Japanese UI** — the interface is Japanese-only, fully retranslated from the original machine translation.
- 🌐 **Browser integration** — a dedicated Chrome extension sends downloads to Tidespeed, and the built-in browser (Windows/macOS) can download GitHub Actions artifacts directly with your login kept in an encrypted profile.
- 🧩 **JavaScript extensions** — add support for video platforms, AI model hubs, cloud storage services, and other download sources.
- 🎬 **Built-in FFmpeg** — JavaScript extensions can use the bundled WebAssembly runtime to merge separate video and audio tracks without re-encoding.
- 🔌 **Automation-ready** — integrate with Tidespeed through its REST API, CLI, webhooks, and post-download scripts.
- 🛠️ **Built-in essentials** — customize headers and the User-Agent, use proxies and GitHub mirrors, receive notifications, and extract archives automatically.
- 🤖 **Automation rules** — route downloads by extension, filename, domain, size, or protocol; schedule bandwidth limits by time of day; detect duplicates; auto-switch slow GitHub downloads to a mirror; and check file integrity before resuming.
- 📊 **Library tools** — download statistics, tags, smart folders, and clipboard watching for download links.
- 🔒 **Safety checks** — VirusTotal scanning for completed tasks and installed extensions, a permission warning before installing extensions, Defender scanning after downloads (Windows), and post-download action chains.
- 🎨 **Appearance** — optional Liquid Glass floating panels and font selection (system fonts, font files, or Google Fonts).

## ⬇️ Download

- [GitHub Releases](https://github.com/seasea1010/TideSpeed/releases) — v2.0.1 is in preparation; Windows builds come first.
- [Homepage](https://tidespeed.pages.dev) · [Wiki](https://github.com/seasea1010/TideSpeed/wiki) · [Chrome extension (CRX)](https://github.com/seasea1010/TideSpeed/raw/main/browser-extension/tidespeed-chrome-extension.crx)

### 🛠️ Command-line tool

Download `tidespeed-cli-v<version>-<platform>-<arch>.zip` for your platform and run `tidespeed` (`tidespeed.exe` on Windows) inside the extracted folder. Intel Macs use `macos-amd64` and Apple Silicon uses `macos-arm64`.

Use `--webview-provider rpc` to connect an extension to an external WebView service.

```sh
tidespeed -D ./downloads https://example.com/demo.zip
tidespeed resolve --extension ./my-extension https://example.com/page
tidespeed --extension ./my-extension -D ./downloads --format json https://example.com/page
tidespeed ext eval -e 'gopeed.host.env.version'
```

By default, downloads refresh the progress bar in place on stdout. The final line shows the saving directory on success or the reason on failure. Use `resolve` to preview filenames and sizes. Pass the directory containing a manifest to `--extension` to load it for one invocation. Downloads save all files returned by the extension in the same session.

All three commands accept `--format json`. A successful download writes one object to stdout, for example `{"status":"completed","files":[{"path":"/downloads/demo.zip","relativePath":"demo.zip","size":1024}]}`. Use the absolute `path` to read a saved file and `size` for its byte count. For files inside the output directory, `relativePath` gives the actual saved name and subdirectories with `/` separators on every platform. Resolve returns the resolved resource and eval returns the script value. A failed operation returns `{"status":"failed","error":"…"}` and exits with a nonzero status. In JSON mode, logs go to stderr. Add `--verbose` to see the progress bar on stderr during the download.

Pass `--proxy http://127.0.0.1:7890` to route resolution, extension fetches and downloads through the same proxy. Run `tidespeed --help` for settings, labels and WebView RPC options.

## 👨‍💻 Development

The Flutter app lives in `ui/flutter`. Windows, macOS, and Linux call the Go core through Dart FFI. Android and iOS use platform channels and gomobile.

### 🌍 Environment

1. Go 1.27.4
2. Flutter 3.41.6

### 📋 Clone

```bash
git clone git@github.com:seasea1010/TideSpeed.git
```

### 🤝 Contributing

See [CONTRIBUTING.md](/CONTRIBUTING.md).

### 🏗️ Build

#### Desktop

Set up Flutter desktop development using the official [Flutter desktop guide](https://docs.flutter.dev/development/platform-integration/desktop), and make sure a working C toolchain is available for cgo. Then run the commands for your platform.

Commands:

- Windows

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/windows/libgopeed.dll github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build windows
```

- macOS

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/macos/Frameworks/libgopeed.dylib github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build macos
```

- Linux

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/linux/bundle/lib/libgopeed.so github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build linux
```

#### Mobile

Mobile builds also require a working cgo toolchain. Install and initialize `gomobile`:

```bash
go install golang.org/x/mobile/cmd/gomobile@latest
go get golang.org/x/mobile/bind
gomobile init
```

Commands:

- Android

```bash
gomobile bind -tags nosqlite -ldflags="-w -s -checklinkname=0" -o ui/flutter/android/app/libs/libgopeed.aar -target=android -androidapi 21 -javapkg="com.gopeed" github.com/GopeedLab/gopeed/bind/mobile
cd ui/flutter
flutter build apk
```

- iOS

```bash
gomobile bind -tags nosqlite -ldflags="-w -s" -o ui/flutter/ios/Frameworks/Libgopeed.xcframework -target=ios github.com/GopeedLab/gopeed/bind/mobile
cd ui/flutter
flutter build ios --no-codesign
```


## ❤️ Credits

Tidespeed is based on [Gopeed](https://github.com/GopeedLab/gopeed) by GopeedLab. The credits below are for the original Gopeed project.

### 👥 Contributors

<a href="https://github.com/GopeedLab/gopeed/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=GopeedLab/gopeed" />
</a>

### 🏢 JetBrains

JetBrains supported the original Gopeed project with free licenses.

[![goland](_docs/img/goland.svg)](https://www.jetbrains.com/?from=gopeed)

## 📄 License

[GPLv3](LICENSE)
