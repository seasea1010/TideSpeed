import Foundation

/// Observable app state on top of GopeedCore. Polls the task list once a
/// second while anything is active (the core's refresh interval drives
/// progress updates) and refreshes immediately on task events.
///
/// Extension points for the Flutter client's extra features (auto rules,
/// post-download chain, bandwidth schedule, duplicate detection, mirrors,
/// stats, clipboard watch, tags, resume check, VirusTotal) belong here as
/// additional invoke calls; the core already exposes all of them through
/// the same dispatch routes the Flutter client uses.
@MainActor
final class AppState: ObservableObject {
    @Published var tasks: [DownloadTask] = []
    @Published var config: DownloaderConfig?
    /// 設定GETの生JSON。設定画面はここから値を読み、部分PUTで書く。
    /// 未知フィールドは送らないので、コア側マージで保持される。
    @Published var rawConfig: [String: Any] = [:]
    @Published var isReady = false
    @Published var startupError: String?
    @Published var lastError: String?
    /// URL handed over via tidespeed:// or a .torrent file; the create
    /// sheet observes this and opens prefilled.
    @Published var pendingCreateURL: String?

    private let core = GopeedCore.shared
    private var pollTask: Task<Void, Never>?

    /// 左下の合計速度。本家 aggregateTaskTransferSpeeds と同じ集計:
    /// 下りは実行中タスクの speed 合計、上りは uploading かつ
    /// 実行中/完了タスクの uploadSpeed 合計。負値は 0 として扱う。
    /// tasks は1秒ポーリング＋タスクイベントで更新されるので、
    /// 一時停止・完了・削除で即座に減り、タスクが無ければ 0 B/s になる。
    var totalSpeed: Int64 {
        tasks.filter { $0.status == .running }
            .reduce(0) { $0 + max(0, $1.progress.speed) }
    }

    var totalUploadSpeed: Int64 {
        tasks.filter { $0.uploading && ($0.status == .running || $0.status == .done) }
            .reduce(0) { $0 + max(0, $1.progress.uploadSpeed) }
    }

    /// 本家のテーマ設定（extra.themeMode / extra.themeColor）。
    var themeModeKey: String { configString(["extra", "themeMode"]) }
    var themeColorKey: String {
        let key = configString(["extra", "themeColor"])
        return key.isEmpty ? "green" : key
    }

    func bootstrap() {
        guard !isReady, startupError == nil else { return }
        do {
            try core.start()
        } catch {
            startupError = "ダウンロードエンジンの起動に失敗しました: \(error.localizedDescription)"
            return
        }
        core.subscribeTaskEvents(mask: 1 | 2) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
        isReady = true
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        Task { await loadConfig() }
    }

    func shutdown() {
        pollTask?.cancel()
        pollTask = nil
        core.stop()
    }

    // MARK: - Tasks

    func refresh() async {
        guard isReady else { return }
        do {
            let query = TaskStatus.allCases.map { "status=\($0.rawValue)" }.joined(separator: "&")
            let fetched: [DownloadTask] = try await core.invoke(
                [DownloadTask].self, method: "GET", path: "api/v1/tasks", query: query
            )
            tasks = fetched.sorted { $0.createdAt > $1.createdAt }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func pause(id: String) async {
        await perform { try await core.invoke(method: "PUT", path: "api/v1/tasks/\(id)/pause") }
    }

    func resume(id: String) async {
        await perform { try await core.invoke(method: "PUT", path: "api/v1/tasks/\(id)/continue") }
    }

    func delete(id: String, force: Bool) async {
        await perform {
            try await core.invoke(method: "DELETE", path: "api/v1/tasks/\(id)", query: "force=\(force)")
        }
    }

    func pause(ids: [String]) async {
        for id in ids { await pause(id: id) }
    }

    func resume(ids: [String]) async {
        for id in ids { await resume(id: id) }
    }

    func delete(ids: [String], force: Bool) async {
        for id in ids { await delete(id: id, force: force) }
    }

    func pauseAll() async {
        await perform { try await core.invoke(method: "PUT", path: "api/v1/tasks/pause") }
    }

    func resumeAll() async {
        await perform { try await core.invoke(method: "PUT", path: "api/v1/tasks/continue") }
    }

    private func perform(_ action: () async throws -> Data) async {
        do {
            _ = try await action()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        await refresh()
    }

    // MARK: - Create

    func resolve(url: String) async throws -> ResolveResult {
        let body = try JSONSerialization.data(withJSONObject: ["req": ["url": url]])
        return try await core.invoke(ResolveResult.self, method: "POST", path: "api/v1/resolve", body: body)
    }

    func releaseResolve(id: String) async {
        guard !id.isEmpty else { return }
        _ = try? await core.invoke(method: "DELETE", path: "api/v1/resolve/\(id)")
    }

    func create(rid: String?, url: String, name: String, path: String, selectFiles: [Int]) async throws {
        var payload: [String: Any] = [
            "req": ["url": url],
            "opts": [
                "name": name,
                "path": path,
                "selectFiles": selectFiles,
            ],
        ]
        if let rid, !rid.isEmpty {
            payload["rid"] = rid
        }
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await core.invoke(method: "POST", path: "api/v1/tasks", body: body)
        await refresh()
    }

    // MARK: - Config

    func loadConfig() async {
        do {
            let data = try await core.invoke(method: "GET", path: "api/v1/config")
            if let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                rawConfig = object
            }
            config = try JSONDecoder().decode(DownloaderConfig.self, from: data)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Partial config PUT: the core merges field by field (nested objects
    /// too), so sending only the changed keys never wipes settings this
    /// UI does not know about. protocolConfig is the exception: the core
    /// replaces that map wholesale, so setProtocolValue resends the whole
    /// map with one key changed.
    func putConfig(_ fields: [String: Any]) async {
        do {
            let body = try JSONSerialization.data(withJSONObject: fields)
            _ = try await core.invoke(method: "PUT", path: "api/v1/config", body: body)
            lastError = nil
            await loadConfig()
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - 設定値の読み書き（パス指定）

    func configValue(_ path: [String]) -> Any? {
        var current: Any? = rawConfig
        for key in path {
            guard let dict = current as? [String: Any] else { return nil }
            current = dict[key]
        }
        return current
    }

    func configBool(_ path: [String], default fallback: Bool = false) -> Bool {
        if let number = configValue(path) as? NSNumber { return number.boolValue }
        return fallback
    }

    func configInt(_ path: [String], default fallback: Int = 0) -> Int {
        if let number = configValue(path) as? NSNumber { return number.intValue }
        return fallback
    }

    func configDouble(_ path: [String], default fallback: Double = 0) -> Double {
        if let number = configValue(path) as? NSNumber { return number.doubleValue }
        return fallback
    }

    func configString(_ path: [String]) -> String {
        configValue(path) as? String ?? ""
    }

    func configStringList(_ path: [String]) -> [String] {
        (configValue(path) as? [Any])?.compactMap { $0 as? String } ?? []
    }

    /// path の末端だけを部分PUTする。例: ["proxy", "enable"] -> {"proxy": {"enable": v}}
    func setConfigValue(_ path: [String], _ value: Any) async {
        guard let last = path.last else { return }
        var payload: [String: Any] = [last: value]
        for key in path.dropLast().reversed() {
            payload = [key: payload]
        }
        await putConfig(payload)
    }

    /// protocolConfig はコアが丸ごと置換するため、既存マップを保持して送る。
    func setProtocolValue(_ proto: String, _ key: String, _ value: Any) async {
        var map = (rawConfig["protocolConfig"] as? [String: Any]) ?? [:]
        var section = (map[proto] as? [String: Any]) ?? [:]
        section[key] = value
        map[proto] = section
        await putConfig(["protocolConfig": map])
    }

    func protocolValue(_ proto: String, _ key: String) -> Any? {
        let map = rawConfig["protocolConfig"] as? [String: Any]
        let section = map?[proto] as? [String: Any]
        return section?[key]
    }

    func protocolBool(_ proto: String, _ key: String, default fallback: Bool = false) -> Bool {
        if let number = protocolValue(proto, key) as? NSNumber { return number.boolValue }
        return fallback
    }

    func protocolInt(_ proto: String, _ key: String, default fallback: Int = 0) -> Int {
        if let number = protocolValue(proto, key) as? NSNumber { return number.intValue }
        return fallback
    }

    func protocolString(_ proto: String, _ key: String) -> String {
        protocolValue(proto, key) as? String ?? ""
    }

    func protocolStringList(_ proto: String, _ key: String) -> [String] {
        (protocolValue(proto, key) as? [Any])?.compactMap { $0 as? String } ?? []
    }

    func setDownloadDir(_ dir: String) async {
        await putConfig(["downloadDir": dir])
    }

    func setMaxRunning(_ value: Int) async {
        await putConfig(["maxRunning": value])
    }

    func setAutoStartTasks(_ value: Bool) async {
        await putConfig(["autoStartTasks": value])
    }

    func setAutoCategorize(_ value: Bool) async {
        await putConfig(["autoCategorize": value])
    }
}

// MARK: - エンジンAPIの残り（拡張・タグ・統計など）

extension AppState {
    /// 生JSONで叩く汎用口。戻り値は data ペイロードをパースしたもの。
    func invokeJSON(
        method: String, path: String, query: String = "", body: [String: Any]? = nil
    ) async throws -> Any? {
        let data = try body.map { try JSONSerialization.data(withJSONObject: $0) }
        let payload = try await GopeedCore.shared.invoke(method: method, path: path, query: query, body: data)
        if payload.isEmpty { return nil }
        // String/number/boolean payloads (e.g. a task id) are top-level
        // fragments; without .fragmentsAllowed parsing them throws.
        return try JSONSerialization.jsonObject(with: payload, options: [.fragmentsAllowed])
    }

    func engineInfo() async -> [String: Any] {
        (try? await invokeJSON(method: "GET", path: "api/v1/info")) as? [String: Any] ?? [:]
    }

    // 拡張機能
    func fetchExtensions() async throws -> [[String: Any]] {
        let result = try await invokeJSON(method: "GET", path: "api/v1/extensions")
        return result as? [[String: Any]] ?? []
    }

    func installExtension(url: String) async throws {
        _ = try await invokeJSON(method: "POST", path: "api/v1/extensions", body: ["url": url])
    }

    func switchExtension(identity: String, enabled: Bool) async throws {
        // 本家 SwitchExtension: status は有効化で true 相当の値を送る
        _ = try await invokeJSON(
            method: "PUT", path: "api/v1/extensions/\(identity)/switch",
            body: ["status": enabled]
        )
    }

    func deleteExtension(identity: String) async throws {
        _ = try await invokeJSON(method: "DELETE", path: "api/v1/extensions/\(identity)")
    }

    func updateExtensionSettings(identity: String, settings: [String: Any]) async throws {
        _ = try await invokeJSON(
            method: "PUT", path: "api/v1/extensions/\(identity)/settings",
            body: ["settings": settings]
        )
    }

    func checkExtensionUpdate(identity: String) async throws -> [String: Any] {
        let result = try await invokeJSON(method: "GET", path: "api/v1/extensions/\(identity)/update")
        return result as? [String: Any] ?? [:]
    }

    func updateExtension(identity: String) async throws {
        _ = try await invokeJSON(method: "POST", path: "api/v1/extensions/\(identity)/update")
    }

    func scanExtensionVirusTotal(identity: String, upload: Bool) async throws -> [String: Any] {
        let result = try await invokeJSON(
            method: "POST", path: "api/v1/extensions/\(identity)/virustotal",
            body: ["upload": upload]
        )
        return result as? [String: Any] ?? [:]
    }

    // タスクの付加操作
    func setTaskTags(id: String, tags: [String]) async {
        await perform {
            let body: [String: Any] = [
                "req": ["url": "", "labels": ["tidespeed.tags": tags.joined(separator: ",")]]
            ]
            let data = try JSONSerialization.data(withJSONObject: body)
            return try await GopeedCore.shared.invoke(method: "PATCH", path: "api/v1/tasks/\(id)", body: data)
        }
    }

    func updateTaskURL(id: String, url: String) async {
        await perform {
            let body: [String: Any] = ["req": ["url": url]]
            let data = try JSONSerialization.data(withJSONObject: body)
            return try await GopeedCore.shared.invoke(method: "PATCH", path: "api/v1/tasks/\(id)", body: data)
        }
    }

    func taskStats(id: String) async -> [String: Any] {
        (try? await invokeJSON(method: "GET", path: "api/v1/tasks/\(id)/stats")) as? [String: Any] ?? [:]
    }

    func scanTaskVirusTotal(id: String, upload: Bool) async throws -> [String: Any] {
        let result = try await invokeJSON(
            method: "POST", path: "api/v1/tasks/\(id)/virustotal", body: ["upload": upload]
        )
        return result as? [String: Any] ?? [:]
    }

    func createBatch(urls: [String], path: String) async throws {
        let reqs: [[String: Any]] = urls.map { url in
            ["req": ["url": url]]
        }
        _ = try await invokeJSON(
            method: "POST", path: "api/v1/tasks/batch",
            body: ["reqs": reqs, "opts": ["path": path], "group": false, "groupName": ""]
        )
        await refresh()
    }

    func testWebhook(url: String) async throws {
        _ = try await invokeJSON(method: "POST", path: "api/v1/webhook/test", body: ["url": url])
    }

    func mirrorCandidates(provider: String, url: String) async -> [String] {
        let result = try? await invokeJSON(
            method: "POST", path: "api/v1/mirrors/\(provider)/candidates", body: ["url": url]
        )
        return (result as? [Any])?.compactMap { $0 as? String } ?? []
    }

    func triggerProtocolJob(protocolName: String, name: String) async throws {
        _ = try await invokeJSON(
            method: "POST", path: "api/v1/protocols/\(protocolName)/jobs/\(name)/trigger"
        )
    }
}

// MARK: - ブラウザ拡張の native host 登録（macOS）

enum NativeHostRegistration {
    static let hostName = "com.seasea1010.tidespeed"
    static let extensionID = "khccnlnalkhmljaeegcfckkjicjjfpdp"

    /// Chromium系ブラウザの NativeMessagingHosts 置き場（macOS）。
    static let browserDirs: [(name: String, relativePath: String)] = [
        ("Google Chrome", "Google/Chrome"),
        ("Chromium", "Chromium"),
        ("Thorium", "Thorium"),
        ("Brave", "BraveSoftware/Brave-Browser"),
        ("Microsoft Edge", "Microsoft Edge"),
        ("Vivaldi", "Vivaldi"),
        ("Arc", "Arc/User Data"),
    ]

    static var hostExecutablePath: String {
        let bundle = Bundle.main.bundleURL
        return bundle.appendingPathComponent("Contents/MacOS/host").path
    }

    static func manifestPath(relativePath: String) -> String {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        return support
            .appendingPathComponent(relativePath)
            .appendingPathComponent("NativeMessagingHosts")
            .appendingPathComponent("\(hostName).json")
            .path
    }

    static func isRegistered() -> Bool {
        browserDirs.contains {
            FileManager.default.fileExists(atPath: manifestPath(relativePath: $0.relativePath))
        }
    }

    /// インストール済みっぽいブラウザ（設定フォルダがあるもの）全部に登録する。
    /// 戻り値は登録できたブラウザ名の一覧。
    @discardableResult
    static func register() throws -> [String] {
        let manifest: [String: Any] = [
            "name": hostName,
            "description": "Tidespeed browser extension host",
            "path": hostExecutablePath,
            "type": "stdio",
            "allowed_origins": ["chrome-extension://\(extensionID)/"],
        ]
        let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted])
        // 設定フォルダがあるブラウザ全部に登録する。Chrome が無くて
        // Brave 等だけある環境でもそちらへ入るよう、先に全件走査する。
        // どれも無ければ Chrome 用に作る（拡張を入れた時に効くように）。
        let installed = browserDirs.filter { browser in
            let dir = (manifestPath(relativePath: browser.relativePath) as NSString)
                .deletingLastPathComponent
            let browserSupportDir = (dir as NSString).deletingLastPathComponent
            return FileManager.default.fileExists(atPath: browserSupportDir)
        }
        let targets = installed.isEmpty ? Array(browserDirs.prefix(1)) : installed
        var done: [String] = []
        for browser in targets {
            let path = manifestPath(relativePath: browser.relativePath)
            let dir = (path as NSString).deletingLastPathComponent
            try FileManager.default.createDirectory(
                atPath: dir, withIntermediateDirectories: true
            )
            try data.write(to: URL(fileURLWithPath: path))
            done.append(browser.name)
        }
        return done
    }
}
