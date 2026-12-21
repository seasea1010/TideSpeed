> **Tidespeed**（代号：seaspeed）是 GopeedLab 的 [Gopeed](https://github.com/GopeedLab/gopeed) 的分支版本，全面修正了日语界面、刷新了主题，并强化了下载默认设置。原作 Gopeed 的致谢与 GPL-3.0 许可证保留如下。Tidespeed 的名称与图标不在 GPL-3.0 适用范围内，未经许可请勿用于其他产品或分发。重新分发时须保留 [NOTICE.md](NOTICE.md) 中的出处声明。

主页：https://tidespeed.pages.dev

# [![](_docs/img/banner.svg)](https://github.com/seasea1010/TideSpeed)

[![Test Status](https://github.com/seasea1010/TideSpeed/workflows/test/badge.svg)](https://github.com/seasea1010/TideSpeed/actions?query=workflow%3Atest)
[![Release](https://img.shields.io/github/release/seasea1010/TideSpeed.svg)](https://github.com/seasea1010/TideSpeed/releases)
[![Download](https://img.shields.io/github/downloads/seasea1010/TideSpeed/total.svg)](https://github.com/seasea1010/TideSpeed/releases)

[下载](https://github.com/seasea1010/TideSpeed/releases)&nbsp;|&ensp;[English](/README.md)&nbsp;· **中文**&nbsp;· [日本語](/README_ja-JP.md)&nbsp;· [正體中文](/README_zh-TW.md)&nbsp;· [Tiếng&nbsp;Việt](/README_vi-VN.md)

## 🚀 介绍

**Tidespeed 是一款免费开源的现代化高速下载器**，适用于桌面端和移动端。支持 **HTTP、FTP、HLS、BitTorrent 种子、磁力链接和 ed2k**。

## ✨ 主要特性

- ⚡ **高速下载** — 多任务并发、HTTP 多连接分段传输和 BitTorrent P2P 下载，充分利用可用带宽。
- 🧲 **多协议支持** — 支持 HTTP/HTTPS、FTP/FTPS/FTPES、HLS、BitTorrent 种子、磁力链接和 ed2k 链接。FTP 支持下载文件和目录，HLS 支持将点播 `.m3u8` 的分片合并为一个可播放文件。
- 🌱 **完整 BT 能力** — 支持 DHT 节点发现、uTP 传输、Web Seed、按文件选择下载、Tracker 管理（含 WebTorrent Tracker）、Peer/分片统计，以及按分享率或时间控制做种。
- 📋 **实用任务管理** — 暂停、续传、重试、批量操作、搜索、状态筛选、下载分类和启动恢复。
- 🪶 **轻量原生体验** — 主界面使用 Flutter 原生渲染，非 Electron，非 WebView 的套壳，安装包更轻量、运行开销更低、响应更流畅。
- 💻 **全平台覆盖** — 支持 Windows、macOS、Linux、Android 和 iOS。
- 🎨 **个性化主题** — 支持跟随系统、浅色、深色三种模式，以及 8 种主题强调色。
- 📐 **响应式界面** — 任务列表、导航、设置和详情视图会针对手机、平板及可调整大小的桌面窗口自动布局。
- 🗣️ **日语界面** — 界面仅提供日语，已全面重译。
- 🌐 **浏览器接管** — 专用 Chrome 扩展将下载发送到 Tidespeed；内置浏览器（Windows/macOS）可直接下载 GitHub Actions 产物，登录信息保存在加密的配置文件中。
- 🧩 **JavaScript 扩展** — 扩展视频网站、AI 模型站、网盘等更多下载源。
- 🎬 **内置 FFmpeg** — JavaScript 扩展可直接调用随 Tidespeed 分发的 WebAssembly 运行时，将独立视频轨与音频轨免转码合并。
- 🔌 **开放接口** — 通过 REST API、CLI、Webhook 和下载后脚本进行自动化。
- 🛠️ **常用内置能力** — 自定义 Header 与 User-Agent、代理、GitHub 镜像、通知和自动解压。
- 🤖 **自动化与安全** — 自动规则、带宽计划、重复检测、镜像自动切换、统计/标签/智能文件夹、VirusTotal 扫描、扩展安装前权限警告、Liquid Glass 与字体更换。

## ⬇️ 下载

- [GitHub Releases](https://github.com/seasea1010/TideSpeed/releases) — v2.0.1 正在准备中，先发布 Windows 版。
- [主页](https://tidespeed.pages.dev) · [Wiki](https://github.com/seasea1010/TideSpeed/wiki) · [Chrome 扩展（CRX）](https://github.com/seasea1010/TideSpeed/raw/main/browser-extension/tidespeed-chrome-extension.crx)

### 🛠️ 命令行工具

从 GitHub Releases 下载对应平台的 `tidespeed-cli-v<版本>-<平台>-<架构>.zip`，解压后运行目录里的 `tidespeed`（Windows 为 `tidespeed.exe`）。Intel Mac 选择 `macos-amd64`，Apple Silicon 选择 `macos-arm64`。

扩展需要 WebView 时，可以用 `--webview-provider rpc` 连接外部服务。

```sh
tidespeed -D ./downloads https://example.com/demo.zip
tidespeed resolve --extension ./my-extension https://example.com/page
tidespeed --extension ./my-extension -D ./downloads --format json https://example.com/page
tidespeed ext eval -e 'gopeed.host.env.version'
```

默认下载时在标准输出原地刷新进度条，成功后显示保存目录，失败时显示原因。`resolve` 预览文件名和大小。`--extension` 在本次调用中加载含有 manifest 的本地目录，下载时在同一进程内保存扩展解析出的全部文件。

三个命令都支持 `--format json`。成功下载后，标准输出写入一个对象，例如 `{"status":"completed","files":[{"path":"/downloads/demo.zip","relativePath":"demo.zip","size":1024}]}`。用绝对路径 `path` 读取文件，用 `size` 断言字节数。输出目录内的文件还包含 `relativePath`，保留实际落盘的子目录和文件名，各平台统一用 `/` 分隔。`resolve` 返回解析结果，`ext eval` 返回脚本值。执行失败时返回 `{"status":"failed","error":"…"}`，进程以非零状态退出。JSON 模式下，日志写入标准错误。加上 `--verbose` 可以在标准错误查看实时进度条。

指定 `--proxy http://127.0.0.1:7890` 可以让资源解析、扩展的 fetch 请求和下载使用同一代理。运行 `tidespeed --help` 查看设置、标签和 WebView RPC 参数。

## 👨‍💻 开发

Flutter 应用位于 `ui/flutter`。Windows、macOS 和 Linux 通过 Dart FFI 调用 Go 核心，Android 和 iOS 通过平台通道与 gomobile 调用。### 🌍 环境要求

1. Go 1.27.4
2. Flutter 3.41.6

### 📋 克隆项目

```bash
git clone git@github.com:seasea1010/TideSpeed.git
```

### 🤝 贡献代码

请参考[贡献指南](CONTRIBUTING_zh-CN.md)

### 🏗️ 编译

#### 桌面端

首先需要按照[flutter desktop 官网文档](https://docs.flutter.dev/development/platform-integration/desktop)进行环境配置，然后需要准备好`cgo`环境，具体可以自行搜索。

构建命令：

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

#### 移动端

同样的也是需要准备好`cgo`环境，接着安装`gomobile`：

```bash
go install golang.org/x/mobile/cmd/gomobile@latest
go get golang.org/x/mobile/bind
gomobile init
```

构建命令：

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


## ❤️ 感谢

Tidespeed 基于 GopeedLab 的 [Gopeed](https://github.com/GopeedLab/gopeed) 开发。以下为原作 Gopeed 项目的致谢。

### 贡献者

<a href="https://github.com/GopeedLab/gopeed/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=GopeedLab/gopeed" />
</a>

### JetBrains

JetBrains 曾为原作 Gopeed 项目提供免费许可证。

[![goland](_docs/img/goland.svg)](https://www.jetbrains.com/?from=gopeed)

## 开源许可

基于 [GPLv3](LICENSE) 协议开源。
