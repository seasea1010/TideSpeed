import AppKit
import SwiftUI

// 拡張機能ページ。本家レールの「拡張機能」から開く。
// 本家と同じく既定はストア（gopeed.com API）で、一覧・検索・並び替え・
// 詳細・インストールまで揃える。インストール済みタブには一覧・
// Git URLからのインストール・有効/無効・削除・更新確認/更新・
// 設定編集・VirusTotalスキャンがある。

struct ExtensionsPageView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    @State private var extensions: [[String: Any]] = []
    @State private var loading = true
    @State private var installURL = ""
    @State private var busy = false
    @State private var message: String?

    // ストア（本家 ExtensionListFilter.market が既定）
    @State private var tab: ExtensionTab = .store
    @State private var storeItems: [StoreExtensionItem] = []
    @State private var storeLoading = false
    @State private var storeLoadingMore = false
    @State private var storeError: String?
    @State private var storeQuery = ""
    @State private var storeSort: StoreSort = .stars
    @State private var storePage = 1
    @State private var storeHasNext = false
    @State private var storeTotal = 0
    @State private var storeLoaded = false
    @State private var installingIDs: Set<String> = []
    @State private var detailItem: StoreExtensionItem?
    @State private var searchTask: Task<Void, Never>?

    enum ExtensionTab: String, CaseIterable {
        case store = "ストア"
        case installed = "インストール済み"
    }

    enum StoreSort: String, CaseIterable {
        case stars = "スター順"
        case installs = "インストール数順"
        case updated = "更新日順"

        var apiValue: String {
            switch self {
            case .stars: return "stars"
            case .installs: return "installs"
            case .updated: return "updated"
            }
        }
    }

    private var installedIDs: Set<String> {
        Set(extensions.compactMap { $0["identity"] as? String })
    }

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    @ViewBuilder
    var body: some View {
        if #available(macOS 26.0, *) {
            extensionsScroll
                .safeAreaBar(edge: .top, spacing: 0) { headerBar }
        } else {
            VStack(spacing: 0) {
                headerBar
                extensionsScroll
            }
        }
    }

    private var headerBar: some View {
            HStack {
                Text("拡張機能")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Picker("", selection: $tab) {
                    ForEach(ExtensionTab.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
                .labelsHidden()
                Button {
                    Task {
                        await reload()
                        if tab == .store { await loadStore(reset: true) }
                    }
                } label: {
                    Label("再読み込み", systemImage: "arrow.clockwise")
                }
                .glassButton()
            }
            .padding(.horizontal, 32)
            .frame(height: TLayout.contentHeaderHeight)
            .padding(.top, TLayout.glassFloatingInset)
    }

    private var extensionsScroll: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let message {
                        Text(message)
                            .font(.callout)
                            .foregroundStyle(palette.textSecondary)
                            .textSelection(.enabled)
                    }

                    if tab == .store {
                        storeSection
                    } else {
                    installCard

                    if loading {
                        HStack(spacing: 12) {
                            ProgressView().controlSize(.small)
                            Text("読み込んでいます…")
                                .foregroundStyle(palette.textSecondary)
                        }
                    } else if extensions.isEmpty {
                        VStack(spacing: 18) {
                            Image(systemName: "puzzlepiece.extension")
                                .font(.system(size: 48, weight: .light))
                                .foregroundStyle(palette.textMuted)
                            Text("拡張機能はまだありません")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                    } else {
                        ForEach(Array(extensions.enumerated()), id: \.offset) { _, ext in
                            ExtensionCard(state: state, palette: palette, ext: ext) {
                                Task { await reload() }
                            }
                        }
                    }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 16)
            }
            .softScrollEdgeTop()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            await reload()
            if !storeLoaded { await loadStore(reset: true) }
        }
        .sheet(item: $detailItem) { item in
            StoreExtensionDetailView(
                palette: palette,
                item: item,
                installed: installedIDs.contains(item.id),
                installing: installingIDs.contains(item.id)
            ) {
                installFromStore(item)
            }
        }
    }

    // MARK: - ストア

    private var storeSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(palette.textMuted)
                    TextField("ストアを検索…", text: $storeQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .onSubmit { Task { await loadStore(reset: true) } }
                        .onChange(of: storeQuery) { _ in scheduleSearch() }
                    if !storeQuery.isEmpty {
                        Button {
                            storeQuery = ""
                            Task { await loadStore(reset: true) }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(palette.textMuted)
                        }
                        .buttonStyle(.plain)
                        .help("検索をクリア")
.accessibilityLabel("検索をクリア")
                    }
                }
                .glassField()
                Picker("", selection: $storeSort) {
                    ForEach(StoreSort.allCases, id: \.self) { sort in
                        Text(sort.rawValue).tag(sort)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 330)
                .labelsHidden()
                .onChange(of: storeSort) { _ in
                    Task { await loadStore(reset: true) }
                }
            }

            if let storeError {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(palette.error)
                    Text(storeError)
                        .font(.callout)
                        .foregroundStyle(palette.textPrimary)
                        .textSelection(.enabled)
                    Spacer(minLength: 0)
                    Button("再試行") {
                        Task { await loadStore(reset: true) }
                    }
                    .glassButton()
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 14, tint: palette.error)
            }

            if storeLoading && storeItems.isEmpty {
                HStack(spacing: 12) {
                    ProgressView().controlSize(.small)
                    Text("ストアを読み込んでいます…")
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.vertical, 32)
            } else if storeItems.isEmpty && storeError == nil {
                VStack(spacing: 14) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(palette.textMuted)
                    Text(storeQuery.isEmpty
                         ? "ストアに拡張機能がありません"
                         : "「\(storeQuery)」に合う拡張機能が見つかりませんでした")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else {
                if storeTotal > 0 {
                    Text("\(storeTotal) 件の拡張機能")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                }
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 300), spacing: 14)],
                    spacing: 14
                ) {
                    ForEach(storeItems) { item in
                        StoreExtensionCard(
                            palette: palette,
                            item: item,
                            installed: installedIDs.contains(item.id),
                            installing: installingIDs.contains(item.id),
                            onDetail: { detailItem = item },
                            onInstall: { installFromStore(item) }
                        )
                    }
                }
                if storeHasNext {
                    HStack {
                        Spacer()
                        Button(storeLoadingMore ? "読み込んでいます…" : "もっと読み込む") {
                            Task { await loadStore(reset: false) }
                        }
                        .glassButton()
                        .disabled(storeLoadingMore)
                        Spacer()
                    }
                } else if !storeItems.isEmpty {
                    Text("これ以上ありません")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
    }

    private func scheduleSearch() {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            await loadStore(reset: true)
        }
    }

    private func loadStore(reset: Bool) async {
        if reset {
            storeLoading = true
            storePage = 1
        } else {
            guard storeHasNext, !storeLoadingMore else { return }
            storeLoadingMore = true
            storePage += 1
        }
        do {
            let page = try await StoreAPI.fetchExtensions(
                page: storePage,
                sort: storeSort.apiValue,
                query: storeQuery
            )
            if reset {
                storeItems = page.items
            } else {
                let known = Set(storeItems.map(\.id))
                storeItems += page.items.filter { !known.contains($0.id) }
            }
            storeHasNext = page.hasNext
            storeTotal = page.total
            storeError = nil
            storeLoaded = true
        } catch {
            if !reset { storePage -= 1 }
            storeError = "ストアを読み込めませんでした: \(error.localizedDescription)"
        }
        storeLoading = false
        storeLoadingMore = false
    }

    private func installFromStore(_ item: StoreExtensionItem) {
        guard !installingIDs.contains(item.id),
              !installedIDs.contains(item.id) else { return }
        installingIDs.insert(item.id)
        Task {
            do {
                try await state.installExtension(url: item.installURL)
                message = "「\(item.displayTitle)」をインストールしました"
                await reload()
                // 本家と同じくインストール数をストアへ報告する（失敗しても無視）
                await StoreAPI.reportInstall(id: item.id)
            } catch {
                message = "インストールできませんでした: \(error.localizedDescription)"
            }
            installingIDs.remove(item.id)
        }
    }

    private var installCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Gitリポジトリからインストール")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(palette.textPrimary)
            HStack(spacing: 8) {
                TextField("https://github.com/…", text: $installURL)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .glassField()
                    .onSubmit { install() }
                Button(busy ? "インストール中…" : "インストール") {
                    install()
                }
                .glassButton(prominent: true)
                .disabled(busy || installURL.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text("インストール前に、拡張機能が要求する権限と作者を確認してください。拡張機能はダウンロード処理に介入できます。")
                .font(.system(size: 12))
                .foregroundStyle(palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .glassCard(cornerRadius: 14)
    }

    private func reload() async {
        loading = true
        do {
            extensions = try await state.fetchExtensions()
            message = nil
        } catch {
            message = "拡張機能を読み込めませんでした: \(error.localizedDescription)"
        }
        loading = false
    }

    private func install() {
        let url = installURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return }
        busy = true
        Task {
            do {
                try await state.installExtension(url: url)
                installURL = ""
                message = "インストールしました"
                await reload()
            } catch {
                message = "インストールできませんでした: \(error.localizedDescription)"
            }
            busy = false
        }
    }
}

struct ExtensionCard: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let ext: [String: Any]
    let onChanged: () -> Void

    @State private var busy = false
    @State private var detail: String?
    @State private var showSettings = false
    @State private var settingValues: [String: String] = [:]

    private var identity: String { ext["identity"] as? String ?? "" }
    private var title: String {
        let title = ext["title"] as? String ?? ""
        return title.isEmpty ? (ext["name"] as? String ?? identity) : title
    }
    private var disabled: Bool { ext["disabled"] as? Bool ?? false }
    private var settings: [[String: Any]] { ext["settings"] as? [[String: Any]] ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "puzzlepiece.extension")
                    .font(.system(size: 18))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 36, height: 36)
                    .glassCard(cornerRadius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text(ext["version"] as? String ?? "")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(palette.textMuted)
                    }
                    Text(ext["description"] as? String ?? "")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                    Text("作者: \(ext["author"] as? String ?? "")")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                }
                Spacer(minLength: 0)
                Toggle("", isOn: Binding(
                    get: { !disabled },
                    set: { enabled in
                        run { try await state.switchExtension(identity: identity, enabled: enabled) }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .help(disabled ? "有効にする" : "無効にする")
.accessibilityLabel(disabled ? "有効にする" : "無効にする")
            }

            HStack(spacing: 8) {
                if !settings.isEmpty {
                    Button(showSettings ? "設定を閉じる" : "設定") {
                        showSettings.toggle()
                        syncSettingValues()
                    }
                    .glassButton()
                }
                Button("更新を確認") {
                    run {
                        let result = try await state.checkExtensionUpdate(identity: identity)
                        let hasUpdate = result["hasUpdate"] as? Bool ?? false
                        let version = result["version"] as? String ?? ""
                        detail = hasUpdate ? "新しいバージョンがあります: \(version)" : "最新です"
                    }
                }
                .glassButton()
                Button("更新") {
                    run { try await state.updateExtension(identity: identity) }
                }
                .glassButton()
                Button("VirusTotalでスキャン") {
                    run {
                        let result = try await state.scanExtensionVirusTotal(identity: identity, upload: false)
                        detail = VirusTotalSummary.text(from: result)
                    }
                }
                .glassButton()
                if let homepage = ext["homepage"] as? String, !homepage.isEmpty,
                   let url = URL(string: homepage) {
                    Button("ホームページ") {
                        NSWorkspace.shared.open(url)
                    }
                    .glassButton()
                }
                Spacer(minLength: 0)
                Button(role: .destructive) {
                    run { try await state.deleteExtension(identity: identity) }
                } label: {
                    Label("削除", systemImage: "trash")
                        .foregroundStyle(palette.error)
                }
                .glassButton()
            }
            .font(.system(size: 13))
            .disabled(busy)

            if showSettings {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(settings.enumerated()), id: \.offset) { _, setting in
                        let name = setting["name"] as? String ?? ""
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(setting["title"] as? String ?? name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.textPrimary)
                                if let description = setting["description"] as? String, !description.isEmpty {
                                    Text(description)
                                        .font(.system(size: 12))
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                            Spacer(minLength: 0)
                            TextField("", text: Binding(
                                get: { settingValues[name] ?? "" },
                                set: { settingValues[name] = $0 }
                            ))
                            .textFieldStyle(.plain)
                            .frame(width: 260)
                            .glassField()
                        }
                    }
                    HStack {
                        Spacer()
                        Button("設定を保存") {
                            saveSettings()
                        }
                        .glassButton(prominent: true)
                    }
                }
                .padding(.top, 4)
            }

            if let detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textSecondary)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 14, interactive: true)
    }

    private func syncSettingValues() {
        for setting in settings {
            guard let name = setting["name"] as? String else { continue }
            if let value = setting["value"] {
                settingValues[name] = "\(value)"
            }
        }
    }

    private func saveSettings() {
        var payload: [String: Any] = [:]
        for setting in settings {
            guard let name = setting["name"] as? String else { continue }
            let raw = settingValues[name] ?? ""
            let type = setting["type"] as? String ?? "string"
            switch type {
            case "bool", "boolean":
                payload[name] = ["true", "1", "yes"].contains(raw.lowercased())
            case "number", "int", "integer":
                payload[name] = Int(raw) ?? 0
            case "float", "double":
                payload[name] = Double(raw) ?? 0
            default:
                payload[name] = raw
            }
        }
        run { try await state.updateExtensionSettings(identity: identity, settings: payload) }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        busy = true
        Task {
            do {
                try await action()
                onChanged()
            } catch {
                detail = error.localizedDescription
            }
            busy = false
        }
    }
}

enum VirusTotalSummary {
    static func text(from report: [String: Any]) -> String {
        // 拡張スキャンは {report: {...}} の形のことがある
        let body = (report["report"] as? [String: Any]) ?? report
        let found = body["found"] as? Bool ?? false
        if !found {
            return "VirusTotal: このファイルは登録されていません"
        }
        let malicious = (body["malicious"] as? NSNumber)?.intValue ?? 0
        let suspicious = (body["suspicious"] as? NSNumber)?.intValue ?? 0
        let total = (body["total"] as? NSNumber)?.intValue ?? 0
        let detected = malicious + suspicious
        if detected == 0 {
            return "VirusTotal: \(total)エンジン中、検出はありませんでした"
        }
        return "VirusTotal: \(total)エンジン中\(detected)件が検出しました"
    }
}

// MARK: - 拡張ストア（gopeed.com API、本家 GopeedSiteApi と同じ口）

struct StoreExtensionItem: Identifiable {
    let id: String
    let repoUrl: String
    let directory: String?
    let name: String
    let author: String
    let title: String
    let description: String
    let icon: String?
    let version: String
    let homepage: String?
    let readme: String?
    let installCount: Int
    let stars: Int
    let topics: [String]
    let updatedAt: String?

    var displayTitle: String { title.isEmpty ? name : title }

    /// 本家 installFromStore と同じ: directory があれば #directory を付ける。
    var installURL: String {
        let dir = (directory ?? "").trimmingCharacters(in: .whitespaces)
        return dir.isEmpty ? repoUrl : "\(repoUrl)#\(dir)"
    }

    init(json: [String: Any]) {
        id = json["id"] as? String ?? ""
        repoUrl = json["repoUrl"] as? String ?? ""
        directory = json["directory"] as? String
        name = json["name"] as? String ?? ""
        author = json["author"] as? String ?? ""
        title = json["title"] as? String ?? ""
        description = json["description"] as? String ?? ""
        icon = json["icon"] as? String
        version = json["version"] as? String ?? "0.0.0"
        homepage = json["homepage"] as? String
        readme = json["readme"] as? String
        installCount = (json["installCount"] as? NSNumber)?.intValue ?? 0
        stars = (json["stars"] as? NSNumber)?.intValue ?? 0
        if let list = json["topics"] as? [Any] {
            topics = list.map { "\($0)" }
        } else if let text = json["topics"] as? String,
                  let data = text.data(using: .utf8),
                  let list = try? JSONSerialization.jsonObject(with: data) as? [Any] {
            topics = list.map { "\($0)" }
        } else {
            topics = []
        }
        updatedAt = json["updatedAt"] as? String
    }
}

enum StoreAPI {
    struct Page {
        let items: [StoreExtensionItem]
        let hasNext: Bool
        let total: Int
    }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    static func fetchExtensions(page: Int, sort: String, query: String) async throws -> Page {
        var components = URLComponents(string: "https://gopeed.com/api/extensions")!
        var items = [
            URLQueryItem(name: "view", value: "summary"),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "limit", value: "20"),
            URLQueryItem(name: "sort", value: sort),
            URLQueryItem(name: "order", value: "desc"),
        ]
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            items.append(URLQueryItem(name: "q", value: trimmed))
        }
        components.queryItems = items
        let object = try await getJSON(components.url!)
        let rawItems = object["data"] as? [[String: Any]] ?? []
        let pagination = object["pagination"] as? [String: Any] ?? [:]
        return Page(
            items: rawItems.map(StoreExtensionItem.init(json:)).filter { !$0.id.isEmpty },
            hasNext: pagination["hasNext"] as? Bool ?? false,
            total: (pagination["total"] as? NSNumber)?.intValue ?? rawItems.count
        )
    }

    static func fetchDetail(id: String, version: String) async throws -> StoreExtensionItem {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "gopeed.com"
        components.percentEncodedPath = "/api/extensions/"
            + (id.addingPercentEncoding(withAllowedCharacters: .alphanumerics
                .union(CharacterSet(charactersIn: "-._~"))) ?? id)
        if !version.isEmpty {
            components.queryItems = [URLQueryItem(name: "version", value: version)]
        }
        guard let url = components.url else {
            throw StoreAPIError.message("詳細のURLを作れませんでした")
        }
        let object = try await getJSON(url)
        return StoreExtensionItem(json: object)
    }

    /// インストール数報告（本家と同じく失敗してもインストール自体は成功扱い）。
    static func reportInstall(id: String) async {
        var request = URLRequest(url: URL(string: "https://gopeed.com/api/extensions/install")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["id": id])
        request.timeoutInterval = 10
        _ = try? await session.data(for: request)
    }

    private static func getJSON(_ url: URL) async throws -> [String: Any] {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse else {
            throw StoreAPIError.message("ストアから応答がありませんでした")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw StoreAPIError.message("ストアの応答がエラーです（HTTP \(http.statusCode)）")
        }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw StoreAPIError.message("ストアの応答形式が不正です")
        }
        return object
    }
}

enum StoreAPIError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

struct StoreExtensionCard: View {
    let palette: TPalette
    let item: StoreExtensionItem
    let installed: Bool
    let installing: Bool
    let onDetail: () -> Void
    let onInstall: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                storeIcon
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(item.displayTitle)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Text(item.version)
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(palette.textMuted)
                    }
                    Text("作者: \(item.author)")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            Text(item.description.isEmpty ? "説明はありません" : item.description)
                .font(.system(size: 12))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(3)
                .frame(minHeight: 45, alignment: .topLeading)
            HStack(spacing: 14) {
                Label("\(item.stars)", systemImage: "star.fill")
                Label("\(item.installCount)", systemImage: "arrow.down.circle")
                Spacer(minLength: 0)
            }
            .font(.system(size: 12).monospacedDigit())
            .foregroundStyle(palette.textMuted)
            HStack(spacing: 8) {
                Button("詳細") { onDetail() }
                    .glassButton()
                Spacer(minLength: 0)
                if installed {
                    Label("インストール済み", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.success)
                } else {
                    Button(installing ? "インストール中…" : "インストール") {
                        onInstall()
                    }
                    .glassButton(prominent: true)
                    .disabled(installing)
                }
            }
            .font(.system(size: 13))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 14, interactive: true)
    }

    @ViewBuilder
    private var storeIcon: some View {
        if let icon = item.icon, let url = URL(string: icon), url.scheme == "https" {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                default:
                    Image(systemName: "puzzlepiece.extension")
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .frame(width: 36, height: 36)
            .glassCard(cornerRadius: 12)
        } else {
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 18))
                .foregroundStyle(palette.textSecondary)
                .frame(width: 36, height: 36)
                .glassCard(cornerRadius: 12)
        }
    }
}

struct StoreExtensionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let palette: TPalette
    let item: StoreExtensionItem
    let installed: Bool
    let installing: Bool
    let onInstall: () -> Void

    @State private var detail: StoreExtensionItem?
    @State private var loading = true
    @State private var errorMessage: String?

    private var shown: StoreExtensionItem { detail ?? item }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(shown.displayTitle)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Text("作者: \(shown.author) ・ \(shown.version)")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                }
                Spacer(minLength: 0)
                if installed {
                    Label("インストール済み", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.success)
                } else {
                    Button(installing ? "インストール中…" : "インストール") {
                        onInstall()
                    }
                    .glassButton(prominent: true)
                    .disabled(installing)
                }
                Button("閉じる") { dismiss() }
                    .glassButton()
                    .keyboardShortcut(.cancelAction)
            }
            .padding(20)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !shown.description.isEmpty {
                        Text(shown.description)
                            .font(.system(size: 14))
                            .foregroundStyle(palette.textPrimary)
                            .textSelection(.enabled)
                    }
                    HStack(spacing: 16) {
                        Label("スター \(shown.stars)", systemImage: "star.fill")
                        Label("インストール \(shown.installCount)", systemImage: "arrow.down.circle")
                        if let updatedAt = shown.updatedAt, !updatedAt.isEmpty {
                            Label(String(updatedAt.prefix(10)), systemImage: "clock")
                        }
                    }
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(palette.textMuted)

                    if !shown.topics.isEmpty {
                        Text(shown.topics.map { "#\($0)" }.joined(separator: "  "))
                            .font(.system(size: 12))
                            .foregroundStyle(palette.textSecondary)
                    }

                    HStack(spacing: 8) {
                        if let homepage = shown.homepage, !homepage.isEmpty,
                           let url = URL(string: homepage), url.scheme == "https" {
                            Button("ホームページ") { NSWorkspace.shared.open(url) }
                                .glassButton()
                        }
                        if let url = URL(string: shown.repoUrl), url.scheme == "https" {
                            Button("リポジトリ") { NSWorkspace.shared.open(url) }
                                .glassButton()
                        }
                    }
                    .font(.system(size: 13))

                    Text("インストール前に、拡張機能が要求する権限と作者を確認してください。拡張機能はダウンロード処理に介入できます。")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)

                    if loading {
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text("詳細を読み込んでいます…")
                                .foregroundStyle(palette.textSecondary)
                        }
                    } else if let errorMessage {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(palette.error)
                            Text(errorMessage)
                                .font(.callout)
                                .textSelection(.enabled)
                            Spacer(minLength: 0)
                            Button("再試行") {
                                Task { await loadDetail() }
                            }
                            .glassButton()
                        }
                        .padding(14)
                        .glassCard(cornerRadius: 14, tint: palette.error)
                    } else if let readme = shown.readme, !readme.isEmpty {
                        Divider()
                        Text(readme)
                            .font(.system(size: 13).monospaced())
                            .foregroundStyle(palette.textSecondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .softScrollEdgeTop()
        }
        .frame(width: 680, height: 560)
        .task { await loadDetail() }
    }

    private func loadDetail() async {
        loading = true
        errorMessage = nil
        // 本家と同じく最大3回まで再試行する
        for attempt in 0..<3 {
            do {
                detail = try await StoreAPI.fetchDetail(id: item.id, version: item.version)
                loading = false
                return
            } catch {
                if attempt == 2 {
                    errorMessage = "詳細を読み込めませんでした: \(error.localizedDescription)"
                } else {
                    try? await Task.sleep(nanoseconds: UInt64(300_000_000 * (attempt + 1)))
                }
            }
        }
        loading = false
    }
}
