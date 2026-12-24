import AppKit
import SwiftUI

// タスク作成シート。URL入力 → 解析（resolve）→ ファイル選択・名前・保存先 → 作成。
// 解析なしの直接作成もできる。シートの地もセクションもボタンも全部ガラス。

struct CreateTaskView: View {
    @ObservedObject var state: AppState
    var initialURL: String = ""
    @Environment(\.dismiss) private var dismiss

    @State private var urlText = ""
    @State private var nameText = ""
    @State private var pathText = ""

    @State private var resolved: ResolveResult?
    @State private var resolvedForURL = ""
    @State private var selectedFiles: Set<Int> = []

    /// Webページとして保存するモード（通常ダウンロードと区別する）。
    @State private var saveAsWebPage = false
    @State private var webPageProgress: WebPageSaveProgress?
    @State private var webPageResult: WebPageSaveResult?
    @State private var webPageDownloader: WebPageDownloader?
    @State private var webPageTask: Task<Void, Never>?

    @State private var isResolving = false
    @State private var isCreating = false
    @State private var didCreate = false
    @State private var errorMessage: String?

    /// URL を書き換えたら解析結果は無効扱いにする（古い結果で作らないため）。
    private var effectiveResolved: ResolveResult? {
        guard let resolved, resolvedForURL == trimmedURL else { return nil }
        return resolved
    }

    private var trimmedURL: String {
        urlText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var selectedSize: Int64 {
        guard let res = effectiveResolved?.res else { return 0 }
        return selectedFiles.reduce(Int64(0)) { sum, index in
            guard res.files.indices.contains(index) else { return sum }
            return sum + res.files[index].size
        }
    }

    private var canCreate: Bool {
        guard !trimmedURL.isEmpty, !isCreating, !isResolving else { return false }
        if saveAsWebPage {
            // Webページ保存は単一の http/https URL のみ
            let lower = trimmedURL.lowercased()
            return (lower.hasPrefix("http://") || lower.hasPrefix("https://"))
                && !trimmedURL.contains("\n")
        }
        if effectiveResolved != nil, selectedFiles.isEmpty { return false }
        return true
    }

    var body: some View {
        ZStack {
            AmbientBackground()
            Color.clear.glassBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    urlSection
                    webPageSection
                    if !saveAsWebPage, let result = effectiveResolved {
                        filesSection(result)
                    }
                    saveSection
                    if let webPageProgress {
                        webPageProgressSection(webPageProgress)
                    }
                    if let webPageResult {
                        webPageResultSection(webPageResult)
                    }
                    if let errorMessage {
                        errorCard(errorMessage)
                    }
                    footer
                }
                .padding(20)
            }
        }
        .frame(width: 580)
        .frame(minHeight: 420, maxHeight: 720)
        .onAppear {
            if urlText.isEmpty, !initialURL.isEmpty {
                urlText = initialURL
            }
            if pathText.isEmpty, let dir = state.config?.downloadDir, !dir.isEmpty {
                pathText = dir
            }
            pasteFromClipboardIfURL()
        }
        .onDisappear {
            // 作成せず閉じたら解析結果を解放する
            if !didCreate, let resolved {
                let id = resolved.id
                Task { await state.releaseResolve(id: id) }
            }
        }
    }

    // MARK: - 見出し

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("タスクを作成")
                .font(.title2.weight(.bold))
            Text("解析を省略して、すぐにタスクを作成することもできます。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - URL

    private var urlSection: some View {
        GlassSection("ダウンロードリンク", systemImage: "link") {
            HStack(spacing: 8) {
                TextField("https://… / magnet:?xt=…", text: $urlText)
                    .textFieldStyle(.plain)
                    .glassField()
                    .onSubmit { resolve() }

                Button {
                    pasteFromClipboard(force: true)
                } label: {
                    Label("ペースト", systemImage: "doc.on.clipboard")
                }
                .glassButton()

                Button {
                    resolve()
                } label: {
                    if isResolving {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("解析中…")
                        }
                    } else {
                        Label("解析", systemImage: "magnifyingglass")
                    }
                }
                .glassButton(prominent: true)
                .disabled(trimmedURL.isEmpty || isResolving || isCreating)
            }

            if let result = effectiveResolved, !result.duplicates.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("重複の可能性があります", systemImage: "exclamationmark.triangle.fill")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color(hex: 0xFFB4AB))
                    ForEach(Array(result.duplicates.enumerated()), id: \.offset) { _, duplicate in
                        Text("\(duplicate.taskName)（\(duplicate.reason)）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let result = effectiveResolved {
                HStack(spacing: 8) {
                    GlassPillLabel(title: "解析済み", systemImage: "checkmark", tint: Color(hex: 0x79C476))
                    Text(result.res.name)
                        .font(.callout)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 0)
                    Text(Format.bytes(result.res.size))
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Webページとして保存

    private var webPageSection: some View {
        GlassSection("保存のしかた", systemImage: "globe") {
            Toggle(isOn: $saveAsWebPage) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Webページとして保存")
                        .font(.callout.weight(.semibold))
                    Text("HTML本体と、参照されているCSS・JS・画像等を並行取得して「サイト名_Full_save.zip」にまとめます。細かい設定はレールの「サイトダウンロード」からできます。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.switch)
            .disabled(isCreating)
        }
    }

    private func webPageProgressSection(_ progress: WebPageSaveProgress) -> some View {
        GlassSection("Webページを保存中", systemImage: "arrow.down.doc") {
            VStack(alignment: .leading, spacing: 8) {
                Text(progress.phase)
                    .font(.callout)
                if progress.total > 0 {
                    ProgressView(
                        value: Double(progress.done),
                        total: Double(max(progress.total, 1))
                    )
                    Text("\(progress.done) / \(progress.total) 件")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView().controlSize(.small)
                }
                Button("中止") {
                    webPageDownloader?.cancel()
                    webPageTask?.cancel()
                }
                .glassButton()
            }
        }
    }

    private func webPageResultSection(_ result: WebPageSaveResult) -> some View {
        GlassSection("保存しました", systemImage: "checkmark.circle") {
            VStack(alignment: .leading, spacing: 8) {
                Text(result.zipPath.map { ($0 as NSString).lastPathComponent }
                     ?? "リソース \(result.savedCount) 件を保存しました")
                    .font(.callout.weight(.semibold))
                Text(result.zipPath ?? result.folderPath)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                HStack(spacing: 8) {
                    Button("Finderで表示") {
                        NSWorkspace.shared.activateFileViewerSelecting(
                            [URL(fileURLWithPath: result.indexPath)]
                        )
                    }
                    .glassButton()
                    Button("ページを開く") {
                        NSWorkspace.shared.open(URL(fileURLWithPath: result.indexPath))
                    }
                    .glassButton()
                }
                if !result.skipped.isEmpty {
                    Text("設定で除外したリソース（\(result.skipped.count)件）")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(result.skipped.prefix(20)) { item in
                        Text("\(item.url) — \(item.reason)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                if !result.failures.isEmpty {
                    Text("取得できなかったリソース（\(result.failures.count)件）")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color(hex: 0xFFB4AB))
                    ForEach(result.failures) { failure in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(failure.url)
                                .font(.caption)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text(failure.reason)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    // MARK: - ファイル一覧

    private func filesSection(_ result: ResolveResult) -> some View {
        GlassSection("ファイル", systemImage: "doc.on.doc") {
            HStack(spacing: 8) {
                Text("\(selectedFiles.count) / \(result.res.files.count) 件選択中")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("合計 \(Format.bytes(selectedSize))")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button("すべてを選択") {
                    selectedFiles = Set(result.res.files.indices)
                }
                .glassButton()
                Button("全部解除") {
                    selectedFiles = []
                }
                .glassButton()
            }
            .font(.callout)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(result.res.files.enumerated()), id: \.offset) { index, file in
                        fileRow(index: index, file: file)
                        if index < result.res.files.count - 1 {
                            Divider()
                        }
                    }
                }
            }
            .frame(maxHeight: 220)
        }
    }

    private func fileRow(index: Int, file: ResourceFile) -> some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(
                get: { selectedFiles.contains(index) },
                set: { isOn in
                    if isOn {
                        selectedFiles.insert(index)
                    } else {
                        selectedFiles.remove(index)
                    }
                }
            )) {
                EmptyView()
            }
            .toggleStyle(.checkbox)
            .labelsHidden()

            VStack(alignment: .leading, spacing: 1) {
                Text(file.name)
                    .font(.callout)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !file.path.isEmpty, file.path != file.name {
                    Text(file.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer(minLength: 8)

            Text(Format.bytes(file.size))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if selectedFiles.contains(index) {
                selectedFiles.remove(index)
            } else {
                selectedFiles.insert(index)
            }
        }
    }

    // MARK: - 名前と保存先

    private var saveSection: some View {
        GlassSection("保存", systemImage: "folder") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text("名前")
                        .frame(width: 52, alignment: .leading)
                        .foregroundStyle(.secondary)
                    TextField("空欄なら自動で決まります", text: $nameText)
                        .textFieldStyle(.plain)
                        .glassField()
                }
                HStack(spacing: 10) {
                    Text("保存先")
                        .frame(width: 52, alignment: .leading)
                        .foregroundStyle(.secondary)
                    TextField("保存先フォルダ", text: $pathText)
                        .textFieldStyle(.plain)
                        .glassField()
                    Button {
                        chooseDirectory()
                    } label: {
                        Label("参照…", systemImage: "folder")
                    }
                    .glassButton()
                }
            }
            .font(.callout)
        }
    }

    // MARK: - エラーとフッター

    private func errorCard(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color(hex: 0xFFB4AB))
            Text(message)
                .font(.callout)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 14, tint: Color(hex: 0xBA1A1A).opacity(0.25))
    }

    private var footer: some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 10) {
                Button("キャンセル") {
                    dismiss()
                }
                .glassButton()
                .keyboardShortcut(.cancelAction)
                .disabled(isCreating)

                Spacer(minLength: 0)

                if effectiveResolved == nil, !saveAsWebPage {
                    Text("直接ダウンロード")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    create()
                } label: {
                    if isCreating {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("作成中…")
                        }
                    } else {
                        Text(saveAsWebPage ? "Webページを保存" : "確認")
                    }
                }
                .glassButton(prominent: true)
                .disabled(!canCreate)
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    // MARK: - 操作

    private func resolve() {
        let url = trimmedURL
        guard !url.isEmpty, !isResolving else { return }
        isResolving = true
        errorMessage = nil
        Task {
            do {
                let result = try await state.resolve(url: url)
                // 前の解析結果が残っていたら解放してから差し替える
                if let old = resolved, old.id != result.id {
                    await state.releaseResolve(id: old.id)
                }
                resolved = result
                resolvedForURL = url
                selectedFiles = Set(result.res.files.indices)
                if nameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    nameText = result.res.name
                }
                if pathText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   !result.suggestedDownloadDir.isEmpty {
                    pathText = result.suggestedDownloadDir
                }
            } catch {
                errorMessage = "解析できませんでした：\(error.localizedDescription)"
            }
            isResolving = false
        }
    }

    private func create() {
        guard canCreate else { return }
        if saveAsWebPage {
            saveWebPage()
            return
        }
        let lines = urlText.split(separator: "\n").map {
            $0.trimmingCharacters(in: .whitespaces)
        }.filter { !$0.isEmpty }
        if lines.count > 1 {
            isCreating = true
            errorMessage = nil
            Task {
                do {
                    try await state.createBatch(
                        urls: lines,
                        path: pathText.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                    didCreate = true
                    isCreating = false
                    dismiss()
                } catch {
                    errorMessage = "作成できませんでした：\(error.localizedDescription)"
                    isCreating = false
                }
            }
            return
        }
        isCreating = true
        errorMessage = nil
        let result = effectiveResolved
        Task {
            do {
                try await state.create(
                    rid: result?.id,
                    url: trimmedURL,
                    name: nameText.trimmingCharacters(in: .whitespacesAndNewlines),
                    path: pathText.trimmingCharacters(in: .whitespacesAndNewlines),
                    selectFiles: result == nil ? [] : selectedFiles.sorted()
                )
                didCreate = true
                isCreating = false
                dismiss()
            } catch {
                errorMessage = "作成できませんでした：\(error.localizedDescription)"
                isCreating = false
            }
        }
    }

    private func saveWebPage() {
        guard let url = URL(string: trimmedURL) else {
            errorMessage = "URLの形式が正しくありません"
            return
        }
        isCreating = true
        errorMessage = nil
        webPageResult = nil
        webPageProgress = WebPageSaveProgress(phase: "ページを取得しています…", done: 0, total: 0)
        let downloader = WebPageDownloader()
        webPageDownloader = downloader
        let destination = pathText.trimmingCharacters(in: .whitespacesAndNewlines)
        webPageTask = Task {
            do {
                let result = try await downloader.save(
                    pageURL: url,
                    destinationDir: destination,
                    options: WebPageSaveOptions()
                ) { progress in
                    Task { @MainActor in
                        webPageProgress = progress
                    }
                }
                webPageResult = result
                didCreate = true
            } catch is CancellationError {
                errorMessage = "Webページの保存を中止しました"
            } catch {
                errorMessage = "Webページを保存できませんでした：\(error.localizedDescription)"
            }
            webPageProgress = nil
            webPageDownloader = nil
            isCreating = false
        }
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "選択"
        panel.message = "保存先フォルダを選んでください"
        let current = pathText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !current.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: current)
        }
        if panel.runModal() == .OK, let url = panel.url {
            pathText = url.path
        }
    }

    private func pasteFromClipboardIfURL() {
        guard urlText.isEmpty else { return }
        pasteFromClipboard(force: false)
    }

    private func pasteFromClipboard(force: Bool) {
        guard let text = NSPasteboard.general.string(forType: .string) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let looksLikeURL = trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://")
            || trimmed.hasPrefix("magnet:") || trimmed.hasPrefix("ftp://")
        if force || looksLikeURL {
            urlText = trimmed
        }
    }
}
