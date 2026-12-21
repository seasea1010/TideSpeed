> **Tidespeed**（コードネーム: seaspeed）は、GopeedLab の [Gopeed](https://github.com/GopeedLab/gopeed) のフォークです。日本語UIの全面修正、テーマの刷新、ダウンロード既定値の強化を行っています。原作 Gopeed のクレジットと GPL-3.0 ライセンスは以下にそのまま残しています。なお、Tidespeed の名前とアイコンは GPL-3.0 の対象外です。他の製品や配布物への無断使用はご遠慮ください。再配布の際は [NOTICE.md](NOTICE.md) の出典表示を残してください。

ホームページ: https://tidespeed.pages.dev

# [![](_docs/img/banner.svg)](https://github.com/seasea1010/TideSpeed)

[![Test Status](https://github.com/seasea1010/TideSpeed/workflows/test/badge.svg)](https://github.com/seasea1010/TideSpeed/actions?query=workflow%3Atest)
[![Release](https://img.shields.io/github/release/seasea1010/TideSpeed.svg)](https://github.com/seasea1010/TideSpeed/releases)
[![Download](https://img.shields.io/github/downloads/seasea1010/TideSpeed/total.svg)](https://github.com/seasea1010/TideSpeed/releases)

[ダウンロード](https://github.com/seasea1010/TideSpeed/releases)&nbsp;|&ensp;[English](/README.md)&nbsp;· [中文](/README_zh-CN.md)&nbsp;· **日本語**&nbsp;· [正體中文](/README_zh-TW.md)&nbsp;· [Tiếng&nbsp;Việt](/README_vi-VN.md)

## 🚀 はじめに

**Tidespeed は、デスクトップとモバイルで使えるモダンな高速ダウンロードマネージャーです。** 無料のオープンソースソフトウェアで、**HTTP、FTP、HLS、BitTorrent ファイル、マグネットリンク、ed2k** に対応しています。

## ✨ 主な機能

- ⚡ **高速ダウンロード** — 複数タスク、HTTP のマルチ接続分割転送、BitTorrent の P2P ダウンロードで帯域を最大限に活用します。
- 🧲 **マルチプロトコル** — HTTP/HTTPS、FTP/FTPS/FTPES、HLS、BitTorrent ファイル、マグネットリンク、ed2k リンクに対応します。FTP ではファイルとディレクトリをダウンロードでき、オンデマンド HLS（`.m3u8`）ではセグメントを 1 つの再生可能なファイルにまとめます。
- 🌱 **充実した BT 機能** — DHT によるピア検出、uTP 転送、Web Seed、ファイル選択、トラッカー管理（WebTorrent 対応）、Peer/ピース統計、共有率または時間によるシード制御。
- 📋 **タスク管理** — 一時停止、再開、再試行、一括操作、検索、状態フィルター、カテゴリ、起動時復元。
- 🪶 **軽量なネイティブ体験** — メイン UI は Flutter でネイティブ描画。Electron 非採用。WebView ラッパーでもありません。パッケージサイズと実行時オーバーヘッドを抑え、軽快な応答性を実現します。
- 💻 **クロスプラットフォーム** — Windows、macOS、Linux、Android、iOS に対応。
- 🎨 **カスタマイズ可能なテーマ** — システム連動、ライト、ダークの各モードと 8 色のアクセントカラーに対応。
- 📐 **レスポンシブ UI** — タスクリスト、ナビゲーション、設定、詳細画面がスマートフォン、タブレット、サイズ変更可能なデスクトップウィンドウに適応。
- 🗣️ **日本語 UI** — UI は日本語のみ。機械翻訳だった日本語を全面修正済みです。
- 🌐 **ブラウザー連携** — Chrome 専用拡張でダウンロードを Tidespeed に送信。内蔵ブラウザー（Windows/macOS）では GitHub にログインしたまま Actions の成果物を直接ダウンロードでき、ログイン情報は暗号化したプロファイルに保存します。
- 🧩 **JavaScript 拡張** — 動画サイト、AI モデルハブ、クラウドストレージなどのダウンロード元を追加できます。
- 🎬 **FFmpeg 内蔵** — JavaScript 拡張は、Tidespeed に同梱された WebAssembly ランタイムで、別々の映像トラックと音声トラックを再エンコードせずに結合できます。
- 🔌 **オープンなインターフェース** — REST API、CLI、Webhook、完了後スクリプトに対応。
- 🛠️ **便利な内蔵機能** — カスタム Header/User-Agent、プロキシ、GitHub ミラー、通知、自動展開。
- 🤖 **自動ルール** — 拡張子・ファイル名・ドメイン・サイズ・プロトコルで振り分け、時間帯ごとの帯域スケジュール、重複ダウンロード検知、遅い GitHub ダウンロードのミラー自動切替、再開時の整合性チェック。
- 📊 **ライブラリ** — ダウンロード統計、タグ、スマートフォルダー、クリップボード監視。
- 🔒 **安全チェック** — 完了タスクとインストール済み拡張の VirusTotal スキャン、拡張インストール前の権限警告、完了後の Defender スキャン（Windows）と後処理チェーン。
- 🎨 **見た目** — Liquid Glass（オン/オフ可）とフォント変更（システム／ファイル／Google Fonts）。

## ⬇️ インストール

- [GitHub Releases](https://github.com/seasea1010/TideSpeed/releases) — v2.0.1 は公開準備中です。Windows 版から順に公開します。
- [ホームページ](https://tidespeed.pages.dev) · [Wiki](https://github.com/seasea1010/TideSpeed/wiki) · [Chrome 拡張機能（CRX）](https://github.com/seasea1010/TideSpeed/raw/main/browser-extension/tidespeed-chrome-extension.crx)

### 🛠️ コマンドラインツール

GitHub Releases から対象環境の `tidespeed-cli-v<version>-<platform>-<arch>.zip` をダウンロードし、展開したフォルダーの `tidespeed`（Windows では `tidespeed.exe`）を実行します。Intel Mac は `macos-amd64`、Apple Silicon は `macos-arm64` を選びます。

```sh
tidespeed -D ./downloads https://example.com/demo.zip
tidespeed resolve --extension ./my-extension https://example.com/page
tidespeed --extension ./my-extension -D ./downloads --format json https://example.com/page
tidespeed ext eval -e 'gopeed.host.env.version'
```

ダウンロード中は進捗が表示されます。`resolve` で対象ファイルを確認できます。`--extension` には `manifest.json` を含むディレクトリを指定します。`--format json` を付けると、解析結果や保存したファイルのパスとサイズを取得できます。

解析とダウンロードにプロキシを使うには `--proxy http://127.0.0.1:7890` を指定します。拡張機能から WebView を使うには `--webview-provider rpc` で外部サービスに接続します。すべてのオプションは `tidespeed --help` で確認できます。

## 👨‍💻 開発

Flutter アプリは `ui/flutter` にあります。Windows、macOS、Linux では Dart FFI を使い、Android と iOS ではプラットフォームチャネルと gomobile を使って Go コアを呼び出します。ネイティブアプリでも外部連携用に REST API を有効にできます。

### 🌍 環境

1. Go 1.27.4
2. Flutter 3.41.6

### 📋 クローン

```bash
git clone git@github.com:seasea1010/TideSpeed.git
```

### 🤝 コントリビュート

[CONTRIBUTING_ja-JP.md](CONTRIBUTING_ja-JP.md) をご参照ください。

### 🏗️ ビルド

#### デスクトップ

まず [Flutter デスクトップ公式ドキュメント](https://docs.flutter.dev/development/platform-integration/desktop) に従って環境を設定し、`cgo` が使える C ツールチェーンを用意します。

コマンド:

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

#### モバイル

モバイルビルドにも `cgo` 環境が必要です。`gomobile` をインストールして初期化します:

```bash
go install golang.org/x/mobile/cmd/gomobile@latest
go get golang.org/x/mobile/bind
gomobile init
```

コマンド:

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


## ❤️ 感謝

Tidespeed は GopeedLab の [Gopeed](https://github.com/GopeedLab/gopeed) をもとにしています。以下は原作 Gopeed プロジェクトへのクレジットです。

### コントリビューター

<a href="https://github.com/GopeedLab/gopeed/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=GopeedLab/gopeed" />
</a>

### JetBrains

JetBrains は原作 Gopeed プロジェクトに無償ライセンスを提供していました。

[![goland](_docs/img/goland.svg)](https://www.jetbrains.com/?from=gopeed)

## ライセンス

[GPLv3](LICENSE)
