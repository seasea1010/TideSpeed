import AppKit
import SwiftUI

// サイトダウンロード画面。レールの「サイトダウンロード」から開く。
// ページのURLを入れると、HTML＋リソースを常に並行取得して
// 「サイト名_Full_save.zip」にまとめる。HTMLだけモードもある。
// 保存先・取らないもの（種別ごとの除外、外部ドメイン、サイズ上限等）を
// 細かく設定でき、設定は次回も覚えている。

struct SiteDownloadPageView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    @State private var urlText = ""
    @State private var destination = ""
    @State private var mode: WebPageSaveMode = .full
    @State private var includeImages = true
    @State private var includeCSS = true
    @State private var includeJS = true
    @State private var includeFonts = true
    @State private var includeMedia = true
    @State private var includeOther = true
    @State private var excludeExternalDomains = false
    @State private var maxResourceMB = 50
    @State private var maxResourceCount = 200

    @State private var isSaving = false
    @State private var progress: WebPageSaveProgress?
    @State private var result: WebPageSaveResult?
    @State private var errorMessage: String?
    @State private var downloader: WebPageDownloader?
    @State private var saveTask: Task<Void, Never>?

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    private var trimmedURL: String {
        urlText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        let lower = trimmedURL.lowercased()
        return !isSaving
            && (lower.hasPrefix("http://") || lower.hasPrefix("https://"))
            && !destination.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("サイトダウンロード")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Text("Webページそのものを保存します。フル保存はHTMLとリソースを並行取得して「サイト名_Full_save.zip」にまとめます（例: YouTube_Full_save.zip）。HTMLだけは「サイト名_HTML_save.html」で保存します。")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                inputSection
                optionsSection

                if let progress {
                    progressSection(progress)
                }
                if let result {
                    resultSection(result)
                }
                if let errorMessage {
                    errorCard(errorMessage)
                }
            }
            .padding(32)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .softScrollEdgeTop()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            loadSettings()
            if destination.isEmpty {
                destination = state.configString(["downloadDir"])
            }
            if urlText.isEmpty,
               let clipboard = NSPasteboard.general.string(forType: .string)?
                   .trimmingCharacters(in: .whitespacesAndNewlines),
               clipboard.hasPrefix("http://") || clipboard.hasPrefix("https://") {
                urlText = clipboard
            }
        }
    }

    // MARK: - 入力

    private var inputSection: some View {
        GlassSection("ページ", systemImage: "globe") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    TextField("https://…", text: $urlText)
                        .textFieldStyle(.plain)
                        .glassField()
                        .onSubmit { start() }
                    Button {
                        if let clipboard = NSPasteboard.general.string(forType: .string) {
                            urlText = clipboard.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    } label: {
                        Label("ペースト", systemImage: "doc.on.clipboard")
                    }
                    .glassButton()
                }

                Picker("保存のしかた", selection: $mode) {
                    ForEach(WebPageSaveMode.allCases) { item in
                        Text(item.label).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                HStack(spacing: 8) {
                    Text("保存先")
                        .font(.callout)
                        .foregroundStyle(palette.textSecondary)
                    TextField("保存先フォルダー", text: $destination)
                        .textFieldStyle(.plain)
                        .glassField()
                    Button {
                        chooseDirectory()
                    } label: {
                        Label("参照…", systemImage: "folder")
                    }
                    .glassButton()
                }

                HStack(spacing: 10) {
                    if isSaving {
                        Button("中止") {
                            downloader?.cancel()
                            saveTask?.cancel()
                        }
                        .glassButton()
                    } else {
                        Button {
                            start()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.down.doc")
                                Text(mode == .full ? "サイトを保存" : "HTMLを保存")
                            }
                            .frame(minWidth: 140)
                        }
                        .buttonStyle(PrimaryActionButtonStyle(palette: palette))
                        .disabled(!canSave)
                    }
                }
            }
        }
    }

    // MARK: - 細かい設定

    private var optionsSection: some View {
        GlassSection("取らないもの・上限", systemImage: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 10) {
                Text("チェックを外した種類は取得しません（元の参照のまま残ります）。")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)

                LazyVGrid(
                    columns: [GridItem(.flexible(), alignment: .leading),
                              GridItem(.flexible(), alignment: .leading),
                              GridItem(.flexible(), alignment: .leading)],
                    alignment: .leading, spacing: 8
                ) {
                    optionToggle("画像", isOn: $includeImages)
                    optionToggle("CSS", isOn: $includeCSS)
                    optionToggle("JS", isOn: $includeJS)
                    optionToggle("フォント", isOn: $includeFonts)
                    optionToggle("動画・音声", isOn: $includeMedia)
                    optionToggle("その他", isOn: $includeOther)
                }
                .disabled(mode == .htmlOnly)

                Toggle(isOn: $excludeExternalDomains) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("外部ドメインのリソースを取らない")
                            .font(.callout)
                        Text("ページと違うホスト（CDN等）のリソースを除外します。")
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .toggleStyle(.switch)
                .disabled(mode == .htmlOnly)

                HStack(spacing: 16) {
                    Stepper(value: $maxResourceMB, in: 0...500, step: 5) {
                        Text(maxResourceMB == 0
                             ? "リソース1件の上限: なし"
                             : "リソース1件の上限: \(maxResourceMB) MB")
                            .font(.callout)
                    }
                    Stepper(value: $maxResourceCount, in: 10...1000, step: 10) {
                        Text("リソース数の上限: \(maxResourceCount) 件")
                            .font(.callout)
                    }
                }
                .disabled(mode == .htmlOnly)

                Text("リソースは常に並行ダウンロードします。ログインが必要なページや取得できないリソースは、理由を表示します。")
                    .font(.caption)
                    .foregroundStyle(palette.textMuted)
            }
        }
    }

    private func optionToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title).font(.callout)
        }
        .toggleStyle(.switch)
    }

    // MARK: - 進捗・結果・エラー

    private func progressSection(_ progress: WebPageSaveProgress) -> some View {
        GlassSection("保存中", systemImage: "arrow.down.doc") {
            VStack(alignment: .leading, spacing: 8) {
                Text(progress.phase)
                    .font(.callout)
                    .foregroundStyle(palette.textPrimary)
                if progress.total > 1 {
                    ProgressView(
                        value: Double(progress.done),
                        total: Double(max(progress.total, 1))
                    )
                    .tint(palette.brand)
                    Text("\(progress.done) / \(progress.total) 件")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.textSecondary)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
        }
    }

    private func resultSection(_ result: WebPageSaveResult) -> some View {
        GlassSection("保存しました", systemImage: "checkmark.circle") {
            VStack(alignment: .leading, spacing: 8) {
                if let zipPath = result.zipPath {
                    Text((zipPath as NSString).lastPathComponent)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text("リソース \(result.savedCount) 件をまとめて保存しました")
                        .font(.callout)
                        .foregroundStyle(palette.textSecondary)
                    Text(zipPath)
                        .font(.caption)
                        .foregroundStyle(palette.textMuted)
                        .textSelection(.enabled)
                } else {
                    Text((result.indexPath as NSString).lastPathComponent)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text(result.indexPath)
                        .font(.caption)
                        .foregroundStyle(palette.textMuted)
                        .textSelection(.enabled)
                }
                HStack(spacing: 8) {
                    Button("Finderで表示") {
                        let target = result.zipPath ?? result.indexPath
                        NSWorkspace.shared.activateFileViewerSelecting(
                            [URL(fileURLWithPath: target)]
                        )
                    }
                    .glassButton()
                    Button("ページを開く") {
                        NSWorkspace.shared.open(URL(fileURLWithPath: result.indexPath))
                    }
                    .glassButton()
                }
                failureList(
                    title: "取得できなかったリソース",
                    items: result.failures, color: palette.error
                )
                failureList(
                    title: "設定で除外したリソース",
                    items: result.skipped, color: palette.textSecondary
                )
            }
        }
    }

    @ViewBuilder
    private func failureList(title: String, items: [WebPageSaveFailure], color: Color) -> some View {
        if !items.isEmpty {
            Text("\(title)（\(items.count)件）")
                .font(.callout.weight(.semibold))
                .foregroundStyle(color)
            ForEach(items.prefix(50)) { item in
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.url)
                        .font(.caption)
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(item.reason)
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }
            }
            if items.count > 50 {
                Text("ほか \(items.count - 50) 件")
                    .font(.caption)
                    .foregroundStyle(palette.textMuted)
            }
        }
    }

    private func errorCard(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(palette.error)
            Text(message)
                .font(.callout)
                .foregroundStyle(palette.textPrimary)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 14, tint: palette.error)
    }

    // MARK: - 操作

    private func start() {
        guard canSave, let url = URL(string: trimmedURL) else {
            if !trimmedURL.isEmpty {
                errorMessage = "URLの形式が正しくありません（http:// か https:// で始まるURLを入れてください）"
            }
            return
        }
        saveSettings()
        isSaving = true
        errorMessage = nil
        result = nil
        progress = WebPageSaveProgress(phase: "ページを取得しています…", done: 0, total: 0)
        let options = WebPageSaveOptions(
            mode: mode,
            includeImages: includeImages,
            includeCSS: includeCSS,
            includeJS: includeJS,
            includeFonts: includeFonts,
            includeMedia: includeMedia,
            includeOther: includeOther,
            excludeExternalDomains: excludeExternalDomains,
            maxResourceMB: maxResourceMB,
            maxResourceCount: maxResourceCount,
            concurrency: 8
        )
        let destinationDir = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        let worker = WebPageDownloader()
        downloader = worker
        saveTask = Task {
            do {
                let saved = try await worker.save(
                    pageURL: url, destinationDir: destinationDir, options: options
                ) { update in
                    Task { @MainActor in progress = update }
                }
                result = saved
            } catch is CancellationError {
                errorMessage = "サイトダウンロードを中止しました"
            } catch {
                errorMessage = "保存できませんでした: \(error.localizedDescription)"
            }
            progress = nil
            downloader = nil
            isSaving = false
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
        if !destination.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: destination)
        }
        if panel.runModal() == .OK, let url = panel.url {
            destination = url.path
        }
    }

    // MARK: - 設定の記憶

    private func loadSettings() {
        let defaults = UserDefaults.standard
        if let raw = defaults.string(forKey: "siteDownload.mode"),
           let saved = WebPageSaveMode(rawValue: raw) {
            mode = saved
        }
        func bool(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
        }
        includeImages = bool("siteDownload.images", true)
        includeCSS = bool("siteDownload.css", true)
        includeJS = bool("siteDownload.js", true)
        includeFonts = bool("siteDownload.fonts", true)
        includeMedia = bool("siteDownload.media", true)
        includeOther = bool("siteDownload.other", true)
        excludeExternalDomains = bool("siteDownload.excludeExternal", false)
        let savedMB = defaults.integer(forKey: "siteDownload.maxMB")
        if defaults.object(forKey: "siteDownload.maxMB") != nil {
            maxResourceMB = savedMB
        }
        let savedCount = defaults.integer(forKey: "siteDownload.maxCount")
        if savedCount > 0 { maxResourceCount = savedCount }
        if let savedDestination = defaults.string(forKey: "siteDownload.destination"),
           !savedDestination.isEmpty {
            destination = savedDestination
        }
    }

    private func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(mode.rawValue, forKey: "siteDownload.mode")
        defaults.set(includeImages, forKey: "siteDownload.images")
        defaults.set(includeCSS, forKey: "siteDownload.css")
        defaults.set(includeJS, forKey: "siteDownload.js")
        defaults.set(includeFonts, forKey: "siteDownload.fonts")
        defaults.set(includeMedia, forKey: "siteDownload.media")
        defaults.set(includeOther, forKey: "siteDownload.other")
        defaults.set(excludeExternalDomains, forKey: "siteDownload.excludeExternal")
        defaults.set(maxResourceMB, forKey: "siteDownload.maxMB")
        defaults.set(maxResourceCount, forKey: "siteDownload.maxCount")
        defaults.set(destination, forKey: "siteDownload.destination")
    }
}
