import AppKit
import ServiceManagement
import SwiftUI

// 設定。本家（Flutter版）と同じ3セクション構成:
//   基本設定（画面／全般／このアプリについて）
//   ダウンロード（全般／HTTP／FTP／BT／HLS／ED2K）
//   詳細設定（APIサーバー／VirusTotal／ネットワーク／開発者）
// 左に幅216のペイン、右に最大920のコンテンツ。素材は全部ガラス。
// 値は設定GETの生JSONから読み、部分PUTで書く（未知フィールド保持）。
// 本家にあって SwiftUI 版で実装できない項目（言語・フォント・表示倍率・
// Liquid Glass切替・ブラウザ拡張・起動時ウィンドウ・進捗ウィンドウ・
// デスクトップ通知・自動ルールの詳細編集など）は置いていない。

enum SettingsSection: String, CaseIterable, Identifiable {
    case basic
    case downloads
    case advanced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .basic: return "基本設定"
        case .downloads: return "ダウンロード"
        case .advanced: return "詳細設定"
        }
    }

    /// 本家アイコン: tune_outlined / download_outlined / code_outlined
    var systemImage: String {
        switch self {
        case .basic: return "slider.horizontal.3"
        case .downloads: return "arrow.down.circle"
        case .advanced: return "chevron.left.forwardslash.chevron.right"
        }
    }
}

/// Settings シーン（⌘,）用。メイン画面のレールから開く場合は
/// ContentView が SettingsPageView をそのまま埋め込む。
struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            AmbientBackground()
            SettingsPageView()
        }
        .frame(minWidth: 860, minHeight: 560)
        .tint(TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey).brand)
    }
}

struct SettingsPageView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var section: SettingsSection = .basic

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    var body: some View {
        HStack(spacing: 0) {
            pane
            content
        }
        .task {
            await state.loadConfig()
        }
    }

    private var pane: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("設定")
                .font(.system(size: 12, weight: .bold))
                .kerning(2.4)
                .foregroundStyle(palette.textMuted)
                .padding(.horizontal, 16)
                .frame(height: TLayout.contentHeaderHeight, alignment: .leading)

            Spacer().frame(height: 8)

            VStack(spacing: 4) {
                ForEach(SettingsSection.allCases) { item in
                    let active = section == item
                    Button {
                        section = item
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.systemImage)
                                .font(.system(size: 16))
                            Text(item.title)
                                .font(.system(size: 14, weight: .medium))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(active ? palette.textPrimary : palette.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassSelection(active: active, tint: palette.brand)
                        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: active)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)

            Spacer()
        }
        .frame(width: TLayout.filterSidebarWidth)
        .frame(maxHeight: .infinity)
        .glassCard(cornerRadius: TLayout.glassRadius)
        .padding(.leading, 4)
        .padding(.trailing, TLayout.glassFloatingInset)
        .padding(.vertical, TLayout.glassFloatingInset)
    }

    @ViewBuilder
    private var content: some View {
        if #available(macOS 26.0, *) {
            settingsScroll
                .safeAreaBar(edge: .top, spacing: 0) { contentHeader }
        } else {
            VStack(spacing: 0) {
                contentHeader
                settingsScroll
            }
        }
    }

    private var contentHeader: some View {
            HStack {
                Text(section.title)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 24)
            .frame(height: TLayout.contentHeaderHeight)
            .padding(.top, TLayout.glassFloatingInset)
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
    }

    private var settingsScroll: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if state.rawConfig.isEmpty {
                        HStack(spacing: 12) {
                            ProgressView().controlSize(.small)
                            Text("設定を読み込んでいます…")
                                .foregroundStyle(palette.textSecondary)
                        }
                    } else {
                        switch section {
                        case .basic: basicSection
                        case .downloads: downloadsSection
                        case .advanced: advancedSection
                        }
                    }

                    if let lastError = state.lastError, !lastError.isEmpty {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(palette.error)
                            Text(lastError)
                                .font(.callout)
                                .textSelection(.enabled)
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .glassCard(cornerRadius: 14, tint: palette.error)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 28)
                .frame(maxWidth: 920)
                .frame(maxWidth: .infinity)
            }
            .softScrollEdgeTop()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 基本設定

    @ViewBuilder
    private var basicSection: some View {
        SettingsBlock(title: "画面", palette: palette) {
            SettingsRow(title: "テーマ", palette: palette) {
                Picker("", selection: themeModeBinding) {
                    Text("システムに合わせる").tag("")
                    Text("ライト").tag("light")
                    Text("ダーク").tag("dark")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 320)
            }
            SettingsRow(title: "アクセントカラー", subtitle: "アプリのアクセントカラーを変更します",
                        palette: palette) {
                HStack(spacing: 10) {
                    ForEach(TThemeColor.all, id: \.key) { color in
                        Button {
                            Task { await state.setConfigValue(["extra", "themeColor"], color.key) }
                        } label: {
                            Circle()
                                .fill(palette.dark ? color.dark : color.light)
                                .frame(width: 24, height: 24)
                                .overlay {
                                    if state.themeColorKey == color.key {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(palette.dark ? color.darkForeground : color.lightForeground)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .help(color.label)
.accessibilityLabel(color.label)
                    }
                }
            }
        }

        SettingsBlock(title: "全般", palette: palette) {
            SettingsRow(title: "PCの起動時に自動で開始する", palette: palette) {
                Toggle("", isOn: launchAtLoginBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            SettingsRow(title: "ブラウザー拡張機能",
                        subtitle: "Chrome / Thorium / BraveなどChromium系ブラウザーにインストールすると、ダウンロードを直接Tidespeedへ送れます",
                        palette: palette) {
                NativeHostControl(state: state, palette: palette)
            }
            SSwitch(state: state, palette: palette,
                    title: "更新を通知する",
                    path: ["extra", "notifyWhenNewVersion"], defaultValue: true)
        }

        SettingsBlock(title: "このアプリについて", palette: palette) {
            SettingsRow(title: "ホームページ", palette: palette) {
                Button("tidespeed.pages.dev") {
                    if let url = URL(string: "https://tidespeed.pages.dev") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .glassButton()
            }
            SettingsRow(title: "バージョン",
                        subtitle: "現在のバージョン \(appVersion)",
                        palette: palette) {
                EmptyView()
            }
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.1"
    }

    private var themeModeBinding: Binding<String> {
        Binding(
            get: { state.themeModeKey },
            set: { value in
                Task { await state.setConfigValue(["extra", "themeMode"], value) }
            }
        )
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { SMAppService.mainApp.status == .enabled },
            set: { enabled in
                do {
                    if enabled {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    state.lastError = "ログイン項目を変更できませんでした: \(error.localizedDescription)"
                }
            }
        )
    }

    // MARK: - ダウンロード

    @ViewBuilder
    private var downloadsSection: some View {
        SettingsBlock(title: "全般", palette: palette) {
            SettingsRow(title: "保存先フォルダー", palette: palette) {
                DownloadDirControl(state: state, palette: palette)
            }
            SettingsRow(title: "ダウンロードカテゴリ", palette: palette, stacked: true) {
                CategoriesControl(state: state, palette: palette)
            }
            SSwitch(state: state, palette: palette,
                    title: "ファイルの種類で自動分類する",
                    subtitle: "既定の保存先フォルダーに保存するとき、ファイル名からカテゴリを判定してカテゴリフォルダーへ振り分けます",
                    path: ["autoCategorize"])
            SettingsRow(title: "自動ルール",
                        subtitle: "条件に合うダウンロードへ保存先や接続数などを自動で適用します。上にあるルールが優先されます。",
                        palette: palette, stacked: true) {
                DownloadRulesControl(state: state, palette: palette)
            }
            SNumber(state: state, palette: palette,
                    title: "同時ダウンロード数",
                    subtitle: "同時にダウンロードできるタスクの最大数",
                    path: ["maxRunning"], range: 1...256)
            SSwitch(state: state, palette: palette,
                    title: "既定で直接ダウンロードする",
                    path: ["extra", "defaultDirectDownload"])
            SSwitch(state: state, palette: palette,
                    title: "起動時に未完了のタスクを自動で開始する",
                    path: ["autoStartTasks"])
            SSwitch(state: state, palette: palette,
                    title: ".torrentファイルからBTタスクを自動で作成する",
                    path: ["autoTorrent", "enable"])
            if state.configBool(["autoTorrent", "enable"]) {
                SSwitch(state: state, palette: palette,
                        title: "BTタスクの作成後に.torrentファイルを削除する",
                        path: ["autoTorrent", "deleteAfterDownload"])
            }
            SSwitch(state: state, palette: palette,
                    title: "ファイルが見つからないタスクを自動で削除する",
                    path: ["autoDeleteMissingFileTasks"])
            SNumber(state: state, palette: palette,
                    title: "全体の速度上限（KB/s）",
                    subtitle: "0で無制限。スケジュールの時間帯ルールが一致する間はそちらが優先されます",
                    path: ["bandwidth", "manualLimitKBps"], range: 0...1048576)
            SSwitch(state: state, palette: palette,
                    title: "時間帯スケジュールを有効にする",
                    subtitle: "曜日と時間帯ごとに速度上限を自動で切り替えます",
                    path: ["bandwidth", "scheduleEnabled"])
            if state.configBool(["bandwidth", "scheduleEnabled"]) {
                SettingsRow(title: "時間帯ルール", palette: palette, stacked: true) {
                    BandwidthRulesControl(state: state, palette: palette)
                }
            }
            SSwitch(state: state, palette: palette,
                    title: "完了後にフォルダーを開く",
                    path: ["postDownload", "openFolder"])
            SText(state: state, palette: palette,
                  title: "完了後にコマンドを実行する",
                  subtitle: "シェルコマンドを実行します。タスク情報は環境変数 TIDESPEED_TASK_PATH などで渡されます",
                  path: ["postDownload", "command"], placeholder: "例: echo done")
        }

        SettingsBlock(title: "HTTP", palette: palette) {
            SProtocolText(state: state, palette: palette,
                          title: "User-Agent",
                          subtitle: "HTTP・HTTPSダウンロードで使う既定のUser-Agent",
                          proto: "http", key: "userAgent", placeholder: "空欄で既定")
            SProtocolNumber(state: state, palette: palette,
                            title: "接続数", proto: "http", key: "connections", range: 1...256)
            SProtocolSwitch(state: state, palette: palette,
                            title: "ファイルの作成日時にサーバーの時刻を使う",
                            proto: "http", key: "useServerCtime")
            SSwitch(state: state, palette: palette,
                    title: "アーカイブを自動で展開する",
                    path: ["archive", "autoExtract"], defaultValue: true)
            if state.configBool(["archive", "autoExtract"], default: true) {
                SSwitch(state: state, palette: palette,
                        title: "展開後にアーカイブを削除する",
                        path: ["archive", "deleteAfterExtract"], defaultValue: true)
            }
            SettingsRow(title: "無制限に再試行",
                        subtitle: "接続ごとに個別に再試行します",
                        palette: palette) {
                Toggle("", isOn: Binding(
                    get: { state.protocolInt("http", "maxRetries", default: 10) == -1 },
                    set: { unlimited in
                        Task { await state.setProtocolValue("http", "maxRetries", unlimited ? -1 : 10) }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            if state.protocolInt("http", "maxRetries", default: 10) != -1 {
                SProtocolNumber(state: state, palette: palette,
                                title: "接続ごとの最大再試行回数",
                                proto: "http", key: "maxRetries", range: 0...100, defaultValue: 10)
            }
        }

        SettingsBlock(title: "FTP", palette: palette) {
            SProtocolNumber(state: state, palette: palette,
                            title: "接続数", proto: "ftp", key: "connections", range: 1...256)
        }

        SettingsBlock(title: "BT", palette: palette) {
            SProtocolNumber(state: state, palette: palette,
                            title: "待ち受けポート", proto: "bt", key: "listenPort", range: 0...65535)
            SettingsRow(title: "DHTを有効にする", palette: palette) {
                Toggle("", isOn: Binding(
                    get: { !state.protocolBool("bt", "disableDht") },
                    set: { enabled in
                        Task { await state.setProtocolValue("bt", "disableDht", !enabled) }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            SettingsRow(title: "PEXを有効にする", palette: palette) {
                Toggle("", isOn: Binding(
                    get: { !state.protocolBool("bt", "disablePex") },
                    set: { enabled in
                        Task { await state.setProtocolValue("bt", "disablePex", !enabled) }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            SProtocolSwitch(state: state, palette: palette,
                            title: "手動で停止するまでシードを続ける",
                            proto: "bt", key: "seedKeep")
            SProtocolDouble(state: state, palette: palette,
                            title: "シード共有率", proto: "bt", key: "seedRatio")
            SProtocolNumber(state: state, palette: palette,
                            title: "シード時間（分）", proto: "bt", key: "seedTime", range: 0...100000)
            SProtocolSwitch(state: state, palette: palette,
                            title: "トラッカーを購読",
                            proto: "bt", key: "autoUpdateTrackers", defaultValue: true)
            SProtocolList(state: state, palette: palette,
                          title: "トラッカー購読URL",
                          subtitle: "1行に1つ",
                          proto: "bt", key: "trackerSubscribeUrls")
            SProtocolList(state: state, palette: palette,
                          title: "トラッカーを追加",
                          subtitle: "1行にトラッカーURLを1つ",
                          proto: "bt", key: "customTrackers")
        }

        SettingsBlock(title: "HLS", palette: palette) {
            SProtocolNumber(state: state, palette: palette,
                            title: "接続数", proto: "hls", key: "segmentConnections", range: 1...256)
            SProtocolNumber(state: state, palette: palette,
                            title: "最大再試行回数", proto: "hls", key: "maxRetries", range: 0...100)
            SProtocolNumber(state: state, palette: palette,
                            title: "タイムアウト（秒）", proto: "hls", key: "timeoutSeconds", range: 0...3600)
            SProtocolSwitch(state: state, palette: palette,
                            title: "コンテンツ長を事前に取得する",
                            proto: "hls", key: "prefetchContentLength")
        }

        SettingsBlock(title: "ED2K", palette: palette) {
            SProtocolNumber(state: state, palette: palette,
                            title: "TCP待ち受けポート", proto: "ed2k", key: "listenPort", range: 0...65535)
            SProtocolNumber(state: state, palette: palette,
                            title: "UDP待ち受けポート", proto: "ed2k", key: "udpPort", range: 0...65535)
            SProtocolText(state: state, palette: palette,
                          title: "サーバーアドレス", subtitle: "host:port",
                          proto: "ed2k", key: "serverAddr", placeholder: "")
            SProtocolText(state: state, palette: palette,
                          title: "server.metの取得元",
                          subtitle: "server.metのURL、またはed2kサーバーリストのリンク",
                          proto: "ed2k", key: "serverMet", placeholder: "")
            SProtocolText(state: state, palette: palette,
                          title: "nodes.datの取得元",
                          subtitle: "nodes.datのパスまたはURL",
                          proto: "ed2k", key: "nodesDat", placeholder: "")
        }
    }

    // MARK: - 詳細設定

    @ViewBuilder
    private var advancedSection: some View {
        SettingsBlock(title: "APIサーバー", palette: palette) {
            SSwitch(state: state, palette: palette,
                    title: "REST APIサーバーを有効にする",
                    path: ["api", "enable"])
            SText(state: state, palette: palette,
                  title: "待ち受けアドレス",
                  path: ["api", "address"], placeholder: "127.0.0.1:9999")
            SText(state: state, palette: palette,
                  title: "APIトークン",
                  path: ["api", "token"], placeholder: "空欄でトークンなし", secure: true)
        }

        SettingsBlock(title: "VirusTotal", palette: palette) {
            SText(state: state, palette: palette,
                  title: "APIキー",
                  subtitle: "virustotal.comで取得したAPIキーを入力してください。ハッシュ照会だけならファイルは送信されません",
                  path: ["virusTotal", "apiKey"], placeholder: "", secure: true)
            SSwitch(state: state, palette: palette,
                    title: "完了時に自動でハッシュ照会",
                    subtitle: "ダウンロード完了時にSHA-256だけをVirusTotalへ照会します。ファイル自体はアップロードしません",
                    path: ["virusTotal", "autoLookup"])
        }

        SettingsBlock(title: "ネットワーク", palette: palette) {
            SSwitch(state: state, palette: palette,
                    title: "プロキシ",
                    path: ["proxy", "enable"])
            if state.configBool(["proxy", "enable"]) {
                SSwitch(state: state, palette: palette,
                        title: "システムのプロキシ",
                        path: ["proxy", "system"])
                SText(state: state, palette: palette,
                      title: "プロトコル",
                      path: ["proxy", "scheme"], placeholder: "http / https / socks5")
                SText(state: state, palette: palette,
                      title: "サーバー",
                      path: ["proxy", "host"], placeholder: "host:port")
                SText(state: state, palette: palette,
                      title: "ユーザー名",
                      path: ["proxy", "usr"], placeholder: "")
                SText(state: state, palette: palette,
                      title: "パスワード",
                      path: ["proxy", "pwd"], placeholder: "", secure: true)
            }
            SSwitch(state: state, palette: palette,
                    title: "GitHubミラーを有効にする",
                    subtitle: "ミラーを使ってGitHubからのダウンロードを高速化します",
                    path: ["githubMirror", "enabled"], defaultValue: true)
            SSwitch(state: state, palette: palette,
                    title: "遅いときにミラーへ自動で切り替える",
                    subtitle: "GitHubからのダウンロードが遅いままのとき、次のミラーへ自動で乗り換えます",
                    path: ["githubMirror", "autoSwitchSlow"], defaultValue: true)
            SettingsRow(title: "GitHubミラー", palette: palette, stacked: true) {
                MirrorsControl(state: state, palette: palette)
            }
        }

        SettingsBlock(title: "開発者", palette: palette) {
            SSwitch(state: state, palette: palette,
                    title: "Webhookを有効にする",
                    subtitle: "タスクが完了または失敗したときに、HTTP POSTで通知します",
                    path: ["webhook", "enable"])
            SList(state: state, palette: palette,
                  title: "エンドポイント",
                  subtitle: "タスクが完了または失敗したときに、これらのエンドポイントへHTTP POSTで通知します（1行に1つ）",
                  path: ["webhook", "urls"])
            SettingsRow(title: "Webhookのテスト", palette: palette) {
                WebhookTestControl(state: state, palette: palette)
            }
            SSwitch(state: state, palette: palette,
                    title: "スクリプトを有効にする",
                    subtitle: "ダウンロードが正常に完了したときにカスタムスクリプトを実行します",
                    path: ["script", "enable"])
            SList(state: state, palette: palette,
                  title: "スクリプト",
                  subtitle: "ダウンロードが正常に完了した後に、これらのスクリプトを実行します（1行に1つ）",
                  path: ["script", "paths"])
            SettingsRow(title: "ログフォルダー", palette: palette) {
                Button("Finderで開く") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: GopeedCore.storageDirectory()))
                }
                .glassButton()
            }
        }
    }
}

// MARK: - 設定の部品（本家 SettingsBlock / SettingsGroup / SettingsItem 相当）

struct SettingsBlock<Content: View>: View {
    let title: String
    let palette: TPalette
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(palette.textPrimary)
            VStack(alignment: .leading, spacing: 18) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .contentCard(cornerRadius: 14)
        }
    }
}

struct SettingsRow<Content: View>: View {
    let title: String
    var subtitle: String?
    let palette: TPalette
    var stacked: Bool = false
    @ViewBuilder let content: Content

    var body: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 10) {
                label
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .top, spacing: 24) {
                label
                    .frame(minWidth: 160, alignment: .leading)
                Spacer(minLength: 0)
                content
            }
        }
    }

    private var label: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(palette.textPrimary)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SSwitch: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let path: [String]
    var defaultValue: Bool = false

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette) {
            Toggle("", isOn: Binding(
                get: { state.configBool(path, default: defaultValue) },
                set: { value in Task { await state.setConfigValue(path, value) } }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
        }
    }
}

struct SProtocolSwitch: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let proto: String
    let key: String
    var defaultValue: Bool = false

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette) {
            Toggle("", isOn: Binding(
                get: { state.protocolBool(proto, key, default: defaultValue) },
                set: { value in Task { await state.setProtocolValue(proto, key, value) } }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
        }
    }
}

struct SNumber: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let path: [String]
    let range: ClosedRange<Int>
    var defaultValue: Int = 0

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette) {
            NumberField(palette: palette,
                        value: state.configInt(path, default: defaultValue),
                        range: range) { value in
                Task { await state.setConfigValue(path, value) }
            }
        }
    }
}

struct SProtocolNumber: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let proto: String
    let key: String
    let range: ClosedRange<Int>
    var defaultValue: Int = 0

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette) {
            NumberField(palette: palette,
                        value: state.protocolInt(proto, key, default: defaultValue),
                        range: range) { value in
                Task { await state.setProtocolValue(proto, key, value) }
            }
        }
    }
}

struct SProtocolDouble: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    let proto: String
    let key: String

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        SettingsRow(title: title, palette: palette) {
            TextField("0", text: $text)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .frame(width: 110)
                .glassField()
                .focused($focused)
                .onSubmit { save() }
                .onAppear { sync() }
                .onChange(of: state.rawConfig.count) { _ in
                    if !focused { sync() }
                }
                .onChange(of: focused) { isFocused in
                    if !isFocused { save() }
                }
        }
    }

    private func sync() {
        let value = (state.protocolValue(proto, key) as? NSNumber)?.doubleValue ?? 0
        text = value == 0 ? "0" : String(value)
    }

    private func save() {
        guard let value = Double(text.trimmingCharacters(in: .whitespaces)) else {
            sync()
            return
        }
        Task { await state.setProtocolValue(proto, key, value) }
    }
}

struct NumberField: View {
    let palette: TPalette
    let value: Int
    let range: ClosedRange<Int>
    let onSave: (Int) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 14).monospacedDigit())
                .frame(width: 90)
                .glassField()
                .focused($focused)
                .onSubmit { save() }
                .onAppear { text = "\(value)" }
                .onChange(of: value) { newValue in
                    if !focused {
                        text = "\(newValue)"
                    }
                }
                .onChange(of: focused) { isFocused in
                    // フォーカスが外れたら保存する（Enterだけにしない）
                    if !isFocused, text != "\(value)" {
                        save()
                    }
                }
            Stepper("", value: Binding(
                get: { value },
                set: { onSave(min(max($0, range.lowerBound), range.upperBound)) }
            ), in: range)
            .labelsHidden()
        }
    }

    private func save() {
        guard let parsed = Int(text.trimmingCharacters(in: .whitespaces)) else {
            text = "\(value)"
            return
        }
        onSave(min(max(parsed, range.lowerBound), range.upperBound))
    }
}

struct SText: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let path: [String]
    var placeholder: String = ""
    var secure: Bool = false

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette) {
            TextValueField(palette: palette,
                           value: state.configString(path),
                           placeholder: placeholder,
                           secure: secure) { value in
                Task { await state.setConfigValue(path, value) }
            }
        }
    }
}

struct SProtocolText: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let proto: String
    let key: String
    var placeholder: String = ""

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette) {
            TextValueField(palette: palette,
                           value: state.protocolString(proto, key),
                           placeholder: placeholder,
                           secure: false) { value in
                Task { await state.setProtocolValue(proto, key, value) }
            }
        }
    }
}

struct TextValueField: View {
    let palette: TPalette
    let value: String
    var placeholder: String = ""
    var secure: Bool = false
    var width: CGFloat = 420
    let onSave: (String) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        Group {
            if secure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .textFieldStyle(.plain)
        .font(.system(size: 14))
        .frame(width: width)
        .glassField()
        .focused($focused)
        .onSubmit { save() }
        .onAppear { text = value }
        .onChange(of: value) { newValue in
            if !focused {
                text = newValue
            }
        }
        .onChange(of: focused) { isFocused in
            if !isFocused, text != value {
                save()
            }
        }
    }

    private func save() {
        onSave(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

struct SList: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let path: [String]

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette, stacked: true) {
            ListValueEditor(palette: palette, values: state.configStringList(path)) { values in
                Task { await state.setConfigValue(path, values) }
            }
        }
    }
}

struct SProtocolList: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let title: String
    var subtitle: String?
    let proto: String
    let key: String

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, palette: palette, stacked: true) {
            ListValueEditor(palette: palette, values: state.protocolStringList(proto, key)) { values in
                Task { await state.setProtocolValue(proto, key, values) }
            }
        }
    }
}

struct ListValueEditor: View {
    let palette: TPalette
    let values: [String]
    let onSave: ([String]) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            TextEditor(text: $text)
                .font(.system(size: 13).monospaced())
                .scrollContentBackground(.hidden)
                .frame(height: 84)
                .padding(8)
                .glassCard(cornerRadius: 10, interactive: true)
                .focused($focused)
                .onAppear { text = values.joined(separator: "\n") }
                .onChange(of: values) { newValues in
                    if !focused {
                        text = newValues.joined(separator: "\n")
                    }
                }
            Button("保存") {
                let lines = text.split(separator: "\n").map {
                    $0.trimmingCharacters(in: .whitespaces)
                }.filter { !$0.isEmpty }
                onSave(lines)
            }
            .glassButton()
        }
    }
}

// MARK: - 保存先フォルダー

struct DownloadDirControl: View {
    @ObservedObject var state: AppState
    let palette: TPalette

    var body: some View {
        HStack(spacing: 8) {
            TextValueField(palette: palette,
                           value: state.configString(["downloadDir"]),
                           placeholder: "保存先フォルダー") { value in
                Task { await state.setDownloadDir(value) }
            }
            Button {
                chooseDirectory()
            } label: {
                Label("参照…", systemImage: "folder")
            }
            .glassButton()
        }
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "選択"
        panel.message = "保存先フォルダーを選んでください"
        let current = state.configString(["downloadDir"])
        if !current.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: current)
        }
        if panel.runModal() == .OK, let url = panel.url {
            Task { await state.setDownloadDir(url.path) }
        }
    }
}

// MARK: - ダウンロードカテゴリ

struct CategoriesControl: View {
    @ObservedObject var state: AppState
    let palette: TPalette

    private var categories: [[String: Any]] {
        (state.rawConfig["categories"] as? [[String: Any]]) ?? []
    }

    private func displayName(_ category: [String: Any]) -> String {
        switch category["nameKey"] as? String {
        case "categoryMusic": return "音楽"
        case "categoryVideo": return "動画"
        case "categoryDocument": return "ドキュメント"
        case "categoryProgram": return "プログラム"
        case "categoryArchive": return "アーカイブ"
        case "categoryImage": return "画像"
        default: return category["name"] as? String ?? ""
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(categories.enumerated()), id: \.offset) { index, category in
                if !(category["isDeleted"] as? Bool ?? false) {
                    HStack(spacing: 10) {
                        if category["isBuiltIn"] as? Bool ?? false {
                            Text(displayName(category))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .frame(width: 110, alignment: .leading)
                        } else {
                            TextValueField(
                                palette: palette,
                                value: category["name"] as? String ?? "",
                                placeholder: "名前",
                                width: 110
                            ) { value in
                                updateCategory(index: index, key: "name", value: value)
                            }
                        }
                        TextValueField(
                            palette: palette,
                            value: ((category["extensions"] as? [Any])?
                                .compactMap { $0 as? String } ?? [])
                                .joined(separator: ", "),
                            placeholder: "拡張子（カンマ区切り）",
                            width: 180
                        ) { value in
                            let extensions = value.split(separator: ",").map {
                                $0.trimmingCharacters(in: .whitespaces).lowercased()
                            }.filter { !$0.isEmpty }
                            updateCategory(index: index, key: "extensions", value: extensions)
                        }
                        Text(category["path"] as? String ?? "")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 0)
                        Button("参照…") {
                            choosePath(index: index)
                        }
                        .glassButton()
                        .font(.system(size: 12))
                        Button {
                            deleteCategory(index: index)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .glassButton()
                        .help("削除")
.accessibilityLabel("削除")
                    }
                }
            }
            Button {
                addCategory()
            } label: {
                Label("カテゴリを追加", systemImage: "plus")
            }
            .glassButton()
        }
    }

    private func save(_ updated: [[String: Any]]) {
        Task { await state.putConfig(["categories": updated]) }
    }

    private func updateCategory(index: Int, key: String, value: Any) {
        var updated = categories
        guard updated.indices.contains(index) else { return }
        updated[index][key] = value
        save(updated)
    }

    private func choosePath(index: Int) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "選択"
        if panel.runModal() == .OK, let url = panel.url {
            var updated = categories
            guard updated.indices.contains(index) else { return }
            updated[index]["path"] = url.path
            save(updated)
        }
    }

    private func deleteCategory(index: Int) {
        var updated = categories
        guard updated.indices.contains(index) else { return }
        if updated[index]["isBuiltIn"] as? Bool ?? false {
            updated[index]["isDeleted"] = true
        } else {
            updated.remove(at: index)
        }
        save(updated)
    }

    private func addCategory() {
        var updated = categories
        let base = state.configString(["downloadDir"])
        updated.append([
            "name": "新しいカテゴリ",
            "path": base,
            "isBuiltIn": false,
            "isDeleted": false,
            "extensions": [String](),
        ])
        save(updated)
    }
}

// MARK: - 時間帯ルール

struct BandwidthRulesControl: View {
    @ObservedObject var state: AppState
    let palette: TPalette

    private var rules: [[String: Any]] {
        let bandwidth = state.rawConfig["bandwidth"] as? [String: Any]
        return (bandwidth?["rules"] as? [[String: Any]]) ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if rules.isEmpty {
                Text("ルールはまだありません")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.textSecondary)
            }
            ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { day in
                            let selected = selectedDays(rule).contains(day)
                            Button(["日", "月", "火", "水", "木", "金", "土"][day]) {
                                toggleDay(index: index, day: day)
                            }
                            .glassButton(prominent: selected)
                            .font(.system(size: 12))
                            .help(selected ? "この曜日を外す" : "この曜日を追加")
.accessibilityLabel(selected ? "この曜日を外す" : "この曜日を追加")
                        }
                        Text(selectedDays(rule).isEmpty ? "毎日" : daysLabel(rule))
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                        Spacer(minLength: 0)
                        Button {
                            deleteRule(index: index)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .glassButton()
                        .help("削除")
.accessibilityLabel("削除")
                    }
                    HStack(spacing: 10) {
                        Text("開始")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                        minutePicker(index: index, key: "startMinute", rule: rule)
                        Text("終了")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                        minutePicker(index: index, key: "endMinute", rule: rule)
                        Text("速度上限")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                        NumberField(
                            palette: palette,
                            value: (rule["limitKBps"] as? NSNumber)?.intValue ?? 0,
                            range: 0...1_000_000
                        ) { value in
                            updateRule(index: index, key: "limitKBps", value: value)
                        }
                        Text("KB/s（0で無制限）")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textMuted)
                    }
                }
                .padding(10)
                .glassCard(cornerRadius: 10)
            }
            Button {
                addRule()
            } label: {
                Label("時間帯ルールを追加", systemImage: "plus")
            }
            .glassButton()
            Text("曜日を選ばない場合は毎日が対象です。開始・終了・速度上限はその場で編集できます。")
                .font(.system(size: 12))
                .foregroundStyle(palette.textMuted)
        }
    }

    private func selectedDays(_ rule: [String: Any]) -> [Int] {
        (rule["days"] as? [Any])?.compactMap { ($0 as? NSNumber)?.intValue } ?? []
    }

    private func toggleDay(index: Int, day: Int) {
        var updated = rules
        guard updated.indices.contains(index) else { return }
        var days = selectedDays(updated[index])
        if days.contains(day) {
            days.removeAll { $0 == day }
        } else {
            days.append(day)
            days.sort()
        }
        updated[index]["days"] = days
        save(updated)
    }

    private func updateRule(index: Int, key: String, value: Any) {
        var updated = rules
        guard updated.indices.contains(index) else { return }
        updated[index][key] = value
        save(updated)
    }

    private func minutePicker(index: Int, key: String, rule: [String: Any]) -> some View {
        let current = (rule[key] as? NSNumber)?.intValue ?? 0
        return Picker("", selection: Binding(
            get: { current },
            set: { updateRule(index: index, key: key, value: $0) }
        )) {
            ForEach(Array(stride(from: 0, to: 24 * 60, by: 30)), id: \.self) { minute in
                Text(timeLabel(minute)).tag(minute)
            }
            if current % 30 != 0 {
                Text(timeLabel(current)).tag(current)
            }
        }
        .labelsHidden()
        .frame(width: 92)
    }

    private func daysLabel(_ rule: [String: Any]) -> String {
        let days = (rule["days"] as? [Any])?.compactMap { ($0 as? NSNumber)?.intValue } ?? []
        if days.isEmpty { return "毎日" }
        let names = ["日", "月", "火", "水", "木", "金", "土"]
        return days.sorted().map { names.indices.contains($0) ? names[$0] : "\($0)" }.joined(separator: "・")
    }

    private func timeLabel(_ value: Any?) -> String {
        timeLabel((value as? NSNumber)?.intValue ?? 0)
    }

    private func timeLabel(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    private func limitLabel(_ rule: [String: Any]) -> String {
        let limit = (rule["limitKBps"] as? NSNumber)?.intValue ?? 0
        return limit == 0 ? "無制限" : "\(limit) KB/s"
    }

    private func save(_ updated: [[String: Any]]) {
        Task { await state.setConfigValue(["bandwidth", "rules"], updated) }
    }

    private func addRule() {
        var updated = rules
        updated.append([
            "days": [Int](),
            "startMinute": 0,
            "endMinute": 360,
            "limitKBps": 1024,
        ])
        save(updated)
    }

    private func deleteRule(index: Int) {
        var updated = rules
        guard updated.indices.contains(index) else { return }
        updated.remove(at: index)
        save(updated)
    }
}

// MARK: - GitHubミラー

struct MirrorsControl: View {
    @ObservedObject var state: AppState
    let palette: TPalette

    @State private var newURL = ""
    @State private var newType = "ghProxy"

    private var mirrors: [[String: Any]] {
        let config = state.rawConfig["githubMirror"] as? [String: Any]
        return (config?["mirrors"] as? [[String: Any]]) ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(mirrors.enumerated()), id: \.offset) { index, mirror in
                if !(mirror["isDeleted"] as? Bool ?? false) {
                    HStack(spacing: 10) {
                        Text(mirror["type"] as? String ?? "")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                        Text(mirror["url"] as? String ?? "")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 0)
                        Button {
                            deleteMirror(index: index)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .glassButton()
                        .help("削除")
.accessibilityLabel("削除")
                    }
                }
            }
            HStack(spacing: 8) {
                Picker("", selection: $newType) {
                    Text("ghProxy").tag("ghProxy")
                    Text("jsDelivr").tag("jsdelivr")
                }
                .labelsHidden()
                .frame(width: 110)
                TextField("ミラーURLを入力", text: $newURL)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .glassField()
                Button("GitHubミラーを追加") {
                    addMirror()
                }
                .glassButton()
                .disabled(newURL.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save(_ updated: [[String: Any]]) {
        Task { await state.setConfigValue(["githubMirror", "mirrors"], updated) }
    }

    private func addMirror() {
        let url = newURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return }
        var updated = mirrors
        updated.append([
            "type": newType,
            "url": url,
            "isBuiltIn": false,
            "isDeleted": false,
        ])
        newURL = ""
        save(updated)
    }

    private func deleteMirror(index: Int) {
        var updated = mirrors
        guard updated.indices.contains(index) else { return }
        if updated[index]["isBuiltIn"] as? Bool ?? false {
            updated[index]["isDeleted"] = true
        } else {
            updated.remove(at: index)
        }
        save(updated)
    }
}

// MARK: - ブラウザ拡張 native host / Webhookテスト / 自動ルール

struct NativeHostControl: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    @State private var status: String?

    var body: some View {
        HStack(spacing: 10) {
            Text(status ?? (NativeHostRegistration.isRegistered() ? "接続用ホスト: 登録済み" : "接続用ホスト: 未登録"))
                .font(.system(size: 13))
                .foregroundStyle(palette.textSecondary)
            Button("登録する") {
                do {
                    let done = try NativeHostRegistration.register()
                    status = "接続用ホスト: 登録済み（\(done.joined(separator: "、"))）"
                } catch {
                    status = "登録に失敗しました: \(error.localizedDescription)"
                }
            }
            .glassButton()
        }
    }
}

struct WebhookTestControl: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    @State private var url = ""
    @State private var result: String?
    @State private var busy = false

    var body: some View {
        HStack(spacing: 8) {
            TextField("WebhookのURLを入力", text: $url)
                .textFieldStyle(.plain)
                .frame(width: 300)
                .glassField()
            Button(busy ? "送信中…" : "テスト") {
                let target = url.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !target.isEmpty else { return }
                busy = true
                Task {
                    do {
                        try await state.testWebhook(url: target)
                        result = "Webhookのテストに成功しました"
                    } catch {
                        result = "Webhookのテストに失敗しました: \(error.localizedDescription)"
                    }
                    busy = false
                }
            }
            .glassButton()
            .disabled(busy || url.trimmingCharacters(in: .whitespaces).isEmpty)
            if let result {
                Text(result)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }
}

/// 自動ルール（config.rules）。条件とアクションを編集できる。
struct DownloadRulesControl: View {
    @ObservedObject var state: AppState
    let palette: TPalette

    private var rules: [[String: Any]] {
        (state.rawConfig["rules"] as? [[String: Any]]) ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if rules.isEmpty {
                Text("ルールはまだありません")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.textSecondary)
            }
            ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                RuleRow(state: state, palette: palette, rule: rule) { updated in
                    var all = rules
                    guard all.indices.contains(index) else { return }
                    if let updated {
                        all[index] = updated
                    } else {
                        all.remove(at: index)
                    }
                    Task { await state.putConfig(["rules": all]) }
                }
            }
            Button {
                var all = rules
                all.append([
                    "id": UUID().uuidString,
                    "name": "新しいルール",
                    "enabled": true,
                    "extensions": [String](),
                    "nameContains": "",
                    "host": "",
                    "minSize": 0,
                    "maxSize": 0,
                    "protocol": "",
                    "action": [
                        "path": "",
                        "category": "",
                        "connections": 0,
                        "startPaused": false,
                        "labels": [String: String](),
                    ],
                ])
                Task { await state.putConfig(["rules": all]) }
            } label: {
                Label("自動ルールを追加", systemImage: "plus")
            }
            .glassButton()
        }
    }
}

struct RuleRow: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let rule: [String: Any]
    let onSave: ([String: Any]?) -> Void

    @State private var expanded = false
    @State private var name = ""
    @State private var extensions = ""
    @State private var nameContains = ""
    @State private var host = ""
    @State private var proto = ""
    @State private var actionPath = ""
    @State private var actionCategory = ""
    @State private var connections = ""
    @State private var minSizeMB = ""
    @State private var maxSizeMB = ""
    @State private var startPaused = false

    private var enabled: Bool { rule["enabled"] as? Bool ?? true }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Toggle("", isOn: Binding(
                    get: { enabled },
                    set: { value in
                        var updated = rule
                        updated["enabled"] = value
                        onSave(updated)
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                Text(rule["name"] as? String ?? "ルール")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer(minLength: 0)
                Button(expanded ? "閉じる" : "編集") {
                    expanded.toggle()
                    sync()
                }
                .glassButton()
                Button(role: .destructive) {
                    onSave(nil)
                } label: {
                    Image(systemName: "trash")
                }
                .glassButton()
                .help("削除")
.accessibilityLabel("削除")
            }
            if expanded {
                ruleField("名前", text: $name)
                ruleField("拡張子（カンマ区切り）", text: $extensions)
                ruleField("名前に含む", text: $nameContains)
                ruleField("ホスト", text: $host)
                ruleField("プロトコル（http / bt / ftp など）", text: $proto)
                ruleField("保存先", text: $actionPath)
                ruleField("カテゴリ", text: $actionCategory)
                ruleField("接続数（0で未指定）", text: $connections)
                ruleField("最小サイズ MB（0で未指定）", text: $minSizeMB)
                ruleField("最大サイズ MB（0で未指定）", text: $maxSizeMB)
                HStack(spacing: 10) {
                    Text("一時停止で開始")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Toggle("", isOn: $startPaused)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                HStack {
                    Spacer()
                    Button("保存") { save() }
                        .glassButton(prominent: true)
                }
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 10)
        .onAppear { sync() }
    }

    private func ruleField(_ label: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.textMuted)
                .frame(width: 190, alignment: .leading)
            TextField("", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .glassField()
        }
    }

    private func sync() {
        // 編集を開くたびに最新のルール内容へ合わせ直す
        name = rule["name"] as? String ?? ""
        extensions = ((rule["extensions"] as? [Any])?.compactMap { $0 as? String } ?? [])
            .joined(separator: ", ")
        nameContains = rule["nameContains"] as? String ?? ""
        host = rule["host"] as? String ?? ""
        proto = rule["protocol"] as? String ?? ""
        let action = rule["action"] as? [String: Any] ?? [:]
        actionPath = action["path"] as? String ?? ""
        actionCategory = action["category"] as? String ?? ""
        connections = "\((action["connections"] as? NSNumber)?.intValue ?? 0)"
        startPaused = action["startPaused"] as? Bool ?? false
        minSizeMB = "\(((rule["minSize"] as? NSNumber)?.int64Value ?? 0) / (1024 * 1024))"
        maxSizeMB = "\(((rule["maxSize"] as? NSNumber)?.int64Value ?? 0) / (1024 * 1024))"
    }

    private func save() {
        var updated = rule
        updated["name"] = name
        updated["extensions"] = extensions.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespaces).lowercased()
        }.filter { !$0.isEmpty }
        updated["nameContains"] = nameContains
        updated["host"] = host
        updated["protocol"] = proto
        updated["minSize"] = (Int64(minSizeMB) ?? 0) * 1024 * 1024
        updated["maxSize"] = (Int64(maxSizeMB) ?? 0) * 1024 * 1024
        var action = rule["action"] as? [String: Any] ?? [:]
        action["path"] = actionPath
        action["category"] = actionCategory
        action["connections"] = Int(connections) ?? 0
        action["startPaused"] = startPaused
        updated["action"] = action
        onSave(updated)
    }
}
