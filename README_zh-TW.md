> **Tidespeed**（代號：seaspeed）是 GopeedLab 的 [Gopeed](https://github.com/GopeedLab/gopeed) 的分支版本，全面修正了日文介面、更新了主題，並強化了下載預設值。原作 Gopeed 的致謝與 GPL-3.0 授權保留如下。Tidespeed 的名稱與圖示不在 GPL-3.0 適用範圍內，未經許可請勿用於其他產品或散布。重新散布時須保留 [NOTICE.md](NOTICE.md) 中的出處聲明。

首頁：https://tidespeed.pages.dev

# [![](_docs/img/banner.svg)](https://github.com/seasea1010/TideSpeed)

[![Test Status](https://github.com/seasea1010/TideSpeed/workflows/test/badge.svg)](https://github.com/seasea1010/TideSpeed/actions?query=workflow%3Atest)
[![Release](https://img.shields.io/github/release/seasea1010/TideSpeed.svg)](https://github.com/seasea1010/TideSpeed/releases)
[![Download](https://img.shields.io/github/downloads/seasea1010/TideSpeed/total.svg)](https://github.com/seasea1010/TideSpeed/releases)

[下載](https://github.com/seasea1010/TideSpeed/releases)&nbsp;|&ensp;[English](/README.md)&nbsp;· [中文](/README_zh-CN.md)&nbsp;· [日本語](/README_ja-JP.md)&nbsp;· **正體中文**&nbsp;· [Tiếng&nbsp;Việt](/README_vi-VN.md)

## 🚀 簡介

**Tidespeed 是一款免費開源的現代化高速下載器**，適用於桌面和行動裝置。支援 **HTTP、FTP、HLS、BitTorrent 種子、磁力連結和 ed2k**。

## ✨ 主要功能

- ⚡ **高速下載** — 多任務並行、HTTP 多連線分段傳輸與 BitTorrent P2P 下載，充分利用可用頻寬。
- 🧲 **多協定支援** — 支援 HTTP/HTTPS、FTP/FTPS/FTPES、HLS、BitTorrent 種子、磁力連結和 ed2k 連結。FTP 可下載檔案和目錄，HLS 可將隨選播放的 `.m3u8` 片段合併成單一可播放檔案。
- 🌱 **完整 BT 功能** — 支援 DHT 節點探索、uTP 傳輸、Web Seed、逐檔選擇、Tracker 管理（含 WebTorrent Tracker）、Peer/分片統計，以及依分享率或時間控制做種。
- 📋 **實用任務管理** — 暫停、續傳、重試、批次操作、搜尋、狀態篩選、分類及啟動恢復。
- 🪶 **輕量原生體驗** — 主介面使用 Flutter 原生渲染，非 Electron，非 WebView 套殼，安裝包更輕量、執行開銷更低、操作回應更流暢。
- 💻 **跨平台** — 支援 Windows、macOS、Linux、Android 與 iOS。
- 🎨 **個人化主題** — 支援跟隨系統、淺色、深色模式及 8 種主題強調色。
- 📐 **響應式介面** — 任務列表、導覽、設定與詳細資訊會配合手機、平板及可調整大小的桌面視窗自動配置。
- 🗣️ **日文介面** — 介面僅提供日文，已全面重譯。
- 🌐 **瀏覽器整合** — 專用 Chrome 擴充功能將下載傳送到 Tidespeed；內建瀏覽器（Windows/macOS）可直接下載 GitHub Actions 產物，登入資訊保存在加密的設定檔中。
- 🧩 **JavaScript 擴充** — 新增影音網站、AI 模型平台、雲端儲存等下載來源。
- 🎬 **內建 FFmpeg** — JavaScript 擴充功能可呼叫隨 Tidespeed 發佈的 WebAssembly 執行環境，直接合併獨立的視訊與音訊軌，無需重新編碼。
- 🔌 **開放介面** — 支援 REST API、CLI、Webhook 及下載後腳本。
- 🛠️ **實用內建能力** — 自訂 Header/User-Agent、Proxy、GitHub 鏡像、通知及自動解壓縮。
- 🤖 **自動化與安全** — 自動規則、頻寬排程、重複偵測、鏡像自動切換、統計/標籤/智慧資料夾、VirusTotal 掃描、擴充功能安裝前權限警告、Liquid Glass 與字體更換。

## ⬇️ 下載

- [GitHub Releases](https://github.com/seasea1010/TideSpeed/releases) — v2.0.1 準備中，先發佈 Windows 版。
- [首頁](https://tidespeed.pages.dev) · [Wiki](https://github.com/seasea1010/TideSpeed/wiki) · [Chrome 擴充功能（CRX）](https://github.com/seasea1010/TideSpeed/raw/main/browser-extension/tidespeed-chrome-extension.crx)

### 🛠️ 命令列工具

從 GitHub Releases 下載對應平台的 `tidespeed-cli-v<版本>-<平台>-<架構>.zip`，解壓後執行 `tidespeed`（Windows 為 `tidespeed.exe`）。Intel Mac 使用 `macos-amd64`，Apple Silicon 使用 `macos-arm64`。

```sh
tidespeed -D ./downloads https://example.com/demo.zip
tidespeed resolve --extension ./my-extension https://example.com/page
tidespeed --extension ./my-extension -D ./downloads --format json https://example.com/page
tidespeed ext eval -e 'gopeed.host.env.version'
```

下載時預設顯示進度。`resolve` 可預覽檔案，`--extension` 指向含有 `manifest.json` 的目錄。加上 `--format json` 可取得解析結果或已下載檔案的路徑與大小。

用 `--proxy http://127.0.0.1:7890` 指定解析及下載使用的代理。擴充功能需要 WebView 時可用 `--webview-provider rpc` 連線至外部服務。執行 `tidespeed --help` 查看完整選項。

## 👨‍💻 開發

Flutter 應用程式位於 `ui/flutter`。Windows、macOS 和 Linux 透過 Dart FFI 呼叫 Go 核心，Android 和 iOS 則使用平台通道與 gomobile。### 🌍 開發環境

1. Go 1.27.4
2. Flutter 3.41.6

### 📋 克隆項目

```bash
git clone git@github.com:seasea1010/TideSpeed.git
```

### 🤝 協助開發

請參考[協助指南](CONTRIBUTING_zh-TW.md)

### 🏗️ 編譯

#### 桌面端

首先需要按照[flutter desktop 官方文檔](https://docs.flutter.dev/development/platform-integration/desktop)配置開發環境，並準備好`cgo`環境，具體方法可以自行搜索。

組建指令：

- windows

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/windows/libgopeed.dll github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build windows
```

- macos

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/macos/Frameworks/libgopeed.dylib github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build macos
```

- linux

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/linux/bundle/lib/libgopeed.so github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build linux
```

#### 移動設備

需要`cgo`環境，並安裝`gomobile`：

```bash
go install golang.org/x/mobile/cmd/gomobile@latest
go get golang.org/x/mobile/bind
gomobile init
```

組建指令：

- android

```bash
gomobile bind -tags nosqlite -ldflags="-w -s -checklinkname=0" -o ui/flutter/android/app/libs/libgopeed.aar -target=android -androidapi 21 -javapkg="com.gopeed" github.com/GopeedLab/gopeed/bind/mobile
cd ui/flutter
flutter build apk
```

- ios

```bash
gomobile bind -tags nosqlite -ldflags="-w -s" -o ui/flutter/ios/Frameworks/Libgopeed.xcframework -target=ios github.com/GopeedLab/gopeed/bind/mobile
cd ui/flutter
flutter build ios --no-codesign
```


## ❤️ 感謝

Tidespeed 是以 GopeedLab 的 [Gopeed](https://github.com/GopeedLab/gopeed) 為基礎開發。以下為原作 Gopeed 專案的致謝。

### 貢獻者

<a href="https://github.com/GopeedLab/gopeed/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=GopeedLab/gopeed" />
</a>

### JetBrains

JetBrains 曾為原作 Gopeed 專案提供免費授權。

[![goland](_docs/img/goland.svg)](https://www.jetbrains.com/?from=gopeed)

## 軟體許可

該軟體遵循 [GPLv3](LICENSE) 。
