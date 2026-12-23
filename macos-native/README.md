# Tidespeed macOS ネイティブ版（SwiftUI）

macOS 版 Tidespeed の SwiftUI ネイティブ実装。ダウンロードエンジンは
これまで通り Go コア（`bind/desktop`）で、UI だけを Flutter から
SwiftUI に置き換える。

## なぜ `macos-native/` か

- 本体リポジトリ（`seasea1010/TideSpeed`）の中に置く。Go コアと
  バージョン・リリースを揃えるためで、別リポジトリに分けると
  `libgopeed.dylib` の受け渡しとバージョン同期が面倒になる。
- Mac ビルド用の `seasea1010/TideSpeed-macOS` リポジトリは
  ワークフロー置き場のまま。本体を checkout して
  `macos-native/scripts/build-app.sh` を叩く。
- Flutter 版（`ui/flutter/`）とは並行して存在する。移行が済むまでは
  どちらも消さない。アイコン素材は当面 Flutter 側の
  `ui/flutter/macos/Runner/Assets.xcassets/AppIcon.appiconset/` を共用する。

## 構成

```
macos-native/
├── Package.swift            Swift Package（実行ファイル Tidespeed + C ターゲット Clibgopeed）
├── Sources/
│   ├── Tidespeed/           SwiftUI アプリ本体
│   └── Clibgopeed/          libgopeed の C ヘッダ側
├── Resources/
│   └── Info.plist           __VERSION__ はビルド時に差し替え
├── scripts/
│   └── build-app.sh         .app 組み立て〜署名〜DMG まで
├── Frameworks/              libgopeed.dylib の置き場（ビルド前に配置、git 管理外）
├── exec/                    host / updater の置き場（同上）
└── dist/                    成果物（Tidespeed.app と DMG、git 管理外）
```

- bundle id: `com.seasea1010.tidespeed`、最低 macOS 13.0。
- `Package.swift` が `-L Frameworks -lgopeed` と
  rpath `@executable_path/../Frameworks` を張るので、配布 `.app` は
  `Contents/Frameworks/libgopeed.dylib` をそのまま読む。
- `host`（ブラウザ拡張用ネイティブホスト）と `updater` は
  `Contents/MacOS/` に同梱する。登録・更新の配線はまだ（下の未対応一覧）。

## ビルド方法

macOS 上で実行する（このスクリプトは macOS 専用）。

先に Go 側の 3 点を、ビルドしたいチャネルと同じアーキテクチャで
用意して置く（universal の場合は fat バイナリ）。

```sh
# リポジトリルートで。arm64 の例（amd64 は Intel Mac 上で同じコマンド）
go build -tags nosqlite -buildmode=c-shared \
  -o macos-native/Frameworks/libgopeed.dylib \
  github.com/GopeedLab/gopeed/bind/desktop
go build -o macos-native/exec/host github.com/GopeedLab/gopeed/cmd/host
go build -o macos-native/exec/updater github.com/GopeedLab/gopeed/cmd/updater
```

universal 用に fat 化する場合は、arm64 / x86_64 の両方を作って
`lipo -create` する（ワークフローがやっているのと同じ）。

そのあとパッケージング:

```sh
macos-native/scripts/build-app.sh arm64 2.0.1
# チャネル: arm64 | amd64 | universal、バージョンは v なし
```

やることは順に: 前提バイナリのアーキテクチャ確認 →
`swift build -c release --arch ...`（universal は両方ビルドして lipo）→
`Tidespeed.app` 組み立て（Info.plist のバージョン差し替え、
`iconutil` で AppIcon.icns 生成）→ ad-hoc 署名 →
実物のアーキテクチャ確認（チャネル不一致で失敗）→ DMG 作成
（`appdmg` があればそれ、無ければ `hdiutil`）。

成果物は `macos-native/dist/` に出る。DMG 名は Flutter 版と同じ
`Tidespeed-v<version>-macos[-arm64|-amd64].dmg`（universal は接尾辞なし）。

### チャネルとランナー

GitHub Actions（`TideSpeed-macOS` リポジトリの `build-macos.yml`）では:

| チャネル | ランナー | 備考 |
|---|---|---|
| arm64 | `macos-latest` | ネイティブ |
| amd64 | `macos-15-intel` | ネイティブ。arm64 ランナーでの `swift build --arch x86_64` クロスビルドに賭けないための選択 |
| universal | `macos-latest` | arm64 はその場で、x86_64 は amd64 lib ジョブ（`macos-15-intel`）の成果物と lipo |

Intel ランナーが将来無くなったら、amd64 は arm64 ランナーでの
クロスビルド（`swift build --arch x86_64` + x86_64 の
`libgopeed.dylib` をリンク）に切り替える必要がある。その場合は
まず test モードで 1 回回して実物のアーキテクチャ確認を通すこと。

### 署名について

ad-hoc 署名のみ（Developer ID 署名・公証なし）。初回起動は
右クリック→「開く」が必要。hardened runtime は付けていない
（ad-hoc だと Team ID が無く、library validation で同梱
`libgopeed.dylib` が読めなくなるため）。

## 未対応一覧（雛形）

- [ ] ブラウザ拡張用ネイティブホスト登録（`host` は同梱のみ。
      Chrome 系への manifest 登録は Swift 側未配線）
- [ ] 自動更新（`updater` は同梱のみ。更新チェック・適用は未配線）
- [ ] Developer ID 署名と公証（notarization）
- [ ] `tidespeed://` / `magnet:` スキームと `.torrent` ファイルの
      受け取り処理（Info.plist には宣言済み、アプリ側の処理は要確認）
- [ ] メニューバー常駐・ログイン時起動など Flutter 版にあった
      OS 連携の棚卸しと移植
- [ ] バージョンの正本（当面ワークフローは `ui/flutter/pubspec.yaml`
      から読む。Flutter 版を畳むときに移す）
- [ ] アイコン素材の移設（当面 Flutter 側の appiconset を共用）
