# Tidespeed ブラウザー拡張機能

Chrome / Thorium / Lumo / Brave / Edgeなど、Chromium系ブラウザーのダウンロードをTidespeedへ送る専用拡張機能です。Firefoxには対応していません。

## できること

- ブラウザーで始まったダウンロードを受け取り、Tidespeedにタスクを作成します（Cookie・Referer・User-Agentも引き継ぎます）
- リンクや画像・動画・音声の右クリックメニュー「Tidespeedでダウンロード」
- ポップアップで受け取りのオン/オフ、確認画面の有無、接続状態の確認、Tidespeedの起動

Tidespeedへ送れなかったときは通知を出し、ブラウザーでダウンロードし直します。

## インストール

1. Tidespeed本体を一度起動する（連携用の登録が自動で行われます）
2. 拡張機能ページ（`chrome://extensions` など）を開き、右上の「デベロッパーモード」をオンにする
3. [CRXファイル](https://github.com/seasea1010/TideSpeed/raw/main/browser-extension/tidespeed-chrome-extension.crx)をダウンロードして、ページへドラッグ＆ドロップする。リリース資産の `tidespeed-chrome-extension.crx` でも同じです。入らない場合は「パッケージ化されていない拡張機能を読み込む」でこのフォルダーを選ぶ

拡張IDは `khccnlnalkhmljaeegcfckkjicjjfpdp` です。

## 権限について

- `downloads`: ダウンロードを受け取るため
- `cookies` と全サイトへのアクセス: ログインが必要なダウンロードでもCookieを引き継ぐため
- `nativeMessaging`: Tidespeed本体と通信するため
- `contextMenus` / `notifications` / `storage`: 右クリックメニュー、失敗通知、設定保存のため

データが外部サーバーへ送られることはありません。通信先は同じPCのTidespeed本体だけです。
