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
    @Published var isReady = false
    @Published var startupError: String?
    @Published var lastError: String?
    /// URL handed over via tidespeed:// or a .torrent file; the create
    /// sheet observes this and opens prefilled.
    @Published var pendingCreateURL: String?

    private let core = GopeedCore.shared
    private var pollTask: Task<Void, Never>?

    var totalSpeed: Int64 {
        tasks.filter { $0.status == .running }.reduce(0) { $0 + $1.progress.speed }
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
            config = try await core.invoke(DownloaderConfig.self, method: "GET", path: "api/v1/config")
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Partial config PUT: the core merges field by field, so sending only
    /// the changed keys never wipes settings this UI does not know about.
    private func putConfig(_ fields: [String: Any]) async {
        do {
            let body = try JSONSerialization.data(withJSONObject: fields)
            _ = try await core.invoke(method: "PUT", path: "api/v1/config", body: body)
            lastError = nil
            await loadConfig()
        } catch {
            lastError = error.localizedDescription
        }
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
