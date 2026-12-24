import Foundation
import SwiftUI

// 接続テスト画面。サイドバー（レール）の「接続テスト」から開く。
// 計測は Fast.com（Netflix Open Connect）。方式は自作拡張
// fast-speedtest-extension-based の実装に合わせる:
//   - 既知トークンで api.fast.com からサーバー一覧を1リクエスト取得
//     （ダメなら fast.com 本体の JS から現在のトークンを取り直す）
//   - 宛先は https の *.nflxvideo.net だけを受け付ける
//   - Ping は HEAD、ダウンロード／アップロードは range/0-26214400
//     （25 MiB）を4並列。エラー応答の分は数えない
// 計測中・結果・エラー・再計測の状態を全部画面に出し、
// 失敗を静かに握りつぶさない。

struct SpeedTestPageView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var model = SpeedTestModel()

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("接続テスト")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Text("Fast.com（Netflix）で Ping・ダウンロード・アップロード速度を計測します。計測には数百MBの通信を使うことがあります。")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                mainCard
                resultCards

                if let error = model.errorMessage {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(palette.error)
                        Text(error)
                            .font(.callout)
                            .foregroundStyle(palette.textPrimary)
                            .textSelection(.enabled)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard(cornerRadius: 14, tint: palette.error.opacity(0.25))
                }

                if !model.serverLabel.isEmpty {
                    Text("サーバー: \(model.serverLabel)")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                }
            }
            .padding(32)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { model.prefetch() }
    }

    private var mainCard: some View {
        VStack(spacing: 14) {
            Text(model.phaseLabel)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.textSecondary)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(model.headlineValue)
                    .font(.system(size: 56, weight: .bold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                    .contentTransition(.numericText())
                Text(model.headlineUnit)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
            }

            if model.isRunning {
                ProgressView(value: model.progressFraction)
                    .progressViewStyle(.linear)
                    .tint(palette.brand)
                    .frame(maxWidth: 420)
            }

            HStack(spacing: 10) {
                if model.isRunning {
                    Button("中止") { model.cancel() }
                        .glassButton()
                } else {
                    Button {
                        model.start()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "gauge.with.dots.needle.67percent")
                            Text(model.hasResult ? "再計測" : "計測開始")
                        }
                        .frame(minWidth: 120)
                    }
                    .buttonStyle(PrimaryActionButtonStyle(palette: palette))
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: TLayout.glassRadius)
        .animation(.easeInOut(duration: 0.25), value: model.headlineValue)
    }

    private var resultCards: some View {
        HStack(spacing: 12) {
            resultCard(title: "Ping", systemImage: "waveform.path.ecg",
                       value: model.pingMs.map { String(format: "%.0f", $0) } ?? "—",
                       unit: "ms",
                       active: model.phase == .pinging)
            resultCard(title: "ダウンロード", systemImage: "arrow.down",
                       value: model.downloadMbps.map { Self.formatMbps($0) } ?? "—",
                       unit: "Mbps",
                       active: model.phase == .downloading)
            resultCard(title: "アップロード", systemImage: "arrow.up",
                       value: model.uploadMbps.map { Self.formatMbps($0) } ?? "—",
                       unit: "Mbps",
                       active: model.phase == .uploading)
        }
    }

    private func resultCard(title: String, systemImage: String, value: String,
                            unit: String, active: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? palette.brand : palette.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 26, weight: .bold).monospacedDigit())
                    .foregroundStyle(palette.textPrimary)
                Text(unit)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
            }
            if active {
                ProgressView().controlSize(.small)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 14, tint: active ? palette.brand.opacity(0.18) : nil)
    }

    static func formatMbps(_ value: Double) -> String {
        if value >= 100 { return String(format: "%.0f", value) }
        if value >= 10 { return String(format: "%.1f", value) }
        return String(format: "%.2f", value)
    }
}

// MARK: - 計測モデル

@MainActor
final class SpeedTestModel: ObservableObject {
    enum Phase: Equatable {
        case idle, discovering, pinging, downloading, uploading, done, failed
    }

    @Published var phase: Phase = .idle
    @Published var pingMs: Double?
    @Published var downloadMbps: Double?
    @Published var uploadMbps: Double?
    @Published var liveMbps: Double = 0
    @Published var progressFraction: Double = 0
    @Published var serverLabel = ""
    @Published var errorMessage: String?

    private var targets: [FastTarget] = []
    private var runTask: Task<Void, Never>?
    private let uploadEngine = FastUploadEngine()

    var isRunning: Bool {
        phase == .discovering || phase == .pinging
            || phase == .downloading || phase == .uploading
    }

    var hasResult: Bool { phase == .done || phase == .failed }

    var phaseLabel: String {
        switch phase {
        case .idle: return "計測開始を押してください"
        case .discovering: return "Fast.com のサーバーを探しています…"
        case .pinging: return "Ping を計測中…"
        case .downloading: return "ダウンロード速度を計測中…"
        case .uploading: return "アップロード速度を計測中…"
        case .done: return "計測完了"
        case .failed: return "計測に失敗しました"
        }
    }

    var headlineValue: String {
        switch phase {
        case .downloading, .uploading:
            return SpeedTestPageView.formatMbps(liveMbps)
        case .pinging:
            return pingMs.map { String(format: "%.0f", $0) } ?? "…"
        case .done:
            return downloadMbps.map { SpeedTestPageView.formatMbps($0) } ?? "—"
        default:
            return downloadMbps.map { SpeedTestPageView.formatMbps($0) } ?? "—"
        }
    }

    var headlineUnit: String {
        phase == .pinging ? "ms" : "Mbps"
    }

    /// 画面を開いた時点でサーバーだけ先に取っておく（開始の反応を速くする）。
    func prefetch() {
        guard targets.isEmpty, !isRunning else { return }
        Task {
            do {
                let found = try await FastCom.discoverTargets()
                targets = found
                serverLabel = found.first?.label ?? ""
            } catch {
                // 開始時に再試行するので、ここでは理由だけ小さく出す
                errorMessage = "サーバー取得に失敗しました（計測開始で再試行します）: \(error.localizedDescription)"
            }
        }
    }

    func start() {
        guard !isRunning else { return }
        errorMessage = nil
        pingMs = nil
        downloadMbps = nil
        uploadMbps = nil
        liveMbps = 0
        progressFraction = 0
        runTask = Task { await run() }
    }

    func cancel() {
        runTask?.cancel()
        uploadEngine.cancelAll()
        phase = .idle
        liveMbps = 0
        progressFraction = 0
        errorMessage = "計測を中止しました"
    }

    private func run() async {
        do {
            if targets.isEmpty {
                phase = .discovering
                targets = try await FastCom.discoverTargets()
                serverLabel = targets.first?.label ?? ""
            }
            guard let first = targets.first else {
                throw FastComError.message("Fast.com のサーバーが見つかりませんでした")
            }

            phase = .pinging
            progressFraction = 0.05
            pingMs = try await FastCom.measurePing(target: first)

            phase = .downloading
            downloadMbps = try await measureTransfer(upload: false)
            if Task.isCancelled { throw CancellationError() }

            phase = .uploading
            uploadMbps = try await measureTransfer(upload: true)
            if Task.isCancelled { throw CancellationError() }

            phase = .done
            progressFraction = 1
            liveMbps = 0
        } catch is CancellationError {
            // cancel() 側で状態を戻してある
        } catch {
            if Task.isCancelled
                || (error as NSError).code == NSURLErrorCancelled {
                return
            }
            phase = .failed
            liveMbps = 0
            progressFraction = 0
            // サーバー一覧が古くなっている可能性があるので次回取り直す
            targets = []
            errorMessage = "計測できませんでした: \(error.localizedDescription)"
        }
    }

    /// 4並列で10秒流し、立ち上がり2秒を除いた区間で平均を出す。
    private func measureTransfer(upload: Bool) async throws -> Double {
        let duration: TimeInterval = 10
        let warmup: TimeInterval = 2
        let counter = ByteCounter()
        let started = Date()
        let deadline = started.addingTimeInterval(duration)

        let workers = (0..<4).map { index in
            Task {
                let target = targets[index % targets.count]
                var failures = 0
                while Date() < deadline, !Task.isCancelled, failures < 3 {
                    do {
                        if upload {
                            try await FastCom.uploadOnce(
                                target: target, counter: counter,
                                engine: uploadEngine, deadline: deadline
                            )
                        } else {
                            try await FastCom.downloadOnce(
                                target: target, counter: counter,
                                engine: uploadEngine, deadline: deadline
                            )
                        }
                        failures = 0
                    } catch is CancellationError {
                        return
                    } catch {
                        failures += 1
                        try? await Task.sleep(nanoseconds: 200_000_000)
                    }
                }
            }
        }

        var warmupBytes: Int64 = 0
        var warmupTaken = false
        var lastBytes: Int64 = 0
        var lastTime = Date()
        while Date() < deadline, !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 200_000_000)
            let now = Date()
            let bytes = counter.value
            if !warmupTaken, now.timeIntervalSince(started) >= warmup {
                warmupBytes = bytes
                warmupTaken = true
            }
            let dt = now.timeIntervalSince(lastTime)
            if dt > 0 {
                let instant = Double(max(0, bytes - lastBytes)) * 8 / dt / 1_000_000
                liveMbps = liveMbps == 0 ? instant : liveMbps * 0.6 + instant * 0.4
            }
            lastBytes = bytes
            lastTime = now
            let elapsed = now.timeIntervalSince(started)
            let base = upload ? 0.55 : 0.1
            progressFraction = base + min(1, elapsed / duration) * 0.4
        }
        workers.forEach { $0.cancel() }
        uploadEngine.cancelAll()
        // ワーカーの終了を少し待ってから集計する
        for worker in workers { _ = await worker.value }

        if Task.isCancelled { throw CancellationError() }
        let total = counter.value
        let measuredBytes = warmupTaken ? total - warmupBytes : total
        let measuredSeconds = warmupTaken ? duration - warmup : duration
        guard measuredBytes > 0 else {
            throw FastComError.message(
                upload ? "アップロードできませんでした（サーバーが応答しませんでした）"
                       : "ダウンロードできませんでした（サーバーが応答しませんでした）"
            )
        }
        return Double(measuredBytes) * 8 / measuredSeconds / 1_000_000
    }
}

// MARK: - Fast.com クライアント

struct FastTarget {
    let url: URL
    let label: String
}

enum FastComError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

/// スレッド安全なバイトカウンタ。
final class ByteCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var bytes: Int64 = 0

    var value: Int64 {
        lock.lock()
        defer { lock.unlock() }
        return bytes
    }

    func add(_ delta: Int64) {
        lock.lock()
        bytes += delta
        lock.unlock()
    }
}

enum FastCom {
    /// 自作拡張と同じ既知トークン。古くなったら本体JSから取り直す。
    static let fallbackToken = "YXNkZmFzZGxmbnNkYWZoYXNkZmhrYWxm"
    static let rangeBytes = 26_214_400 // 25 MiB

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    /// アップロード用ペイロード（使い回す）。
    static let uploadPayload = Data(count: rangeBytes)

    static func rangeURL(_ target: URL, bytes: Int) -> URL {
        var components = URLComponents(url: target, resolvingAgainstBaseURL: false)
        var path = components?.path ?? ""
        if path.hasSuffix("/") { path.removeLast() }
        components?.path = path + "/range/0-\(bytes)"
        var url = components?.url ?? target
        url = url.appendingQueryItem(name: "n", value: "\(Double.random(in: 0..<1))")
        return url
    }

    static func isFastTarget(_ url: URL) -> Bool {
        url.scheme == "https" && (url.host?.hasSuffix(".nflxvideo.net") ?? false)
    }

    static func discoverTargets() async throws -> [FastTarget] {
        do {
            return try await fetchTargets(token: fallbackToken)
        } catch {
            // トークンが回転していたら fast.com 本体から現在のものを取る
            let token = try await scrapeToken()
            if token == fallbackToken { throw error }
            return try await fetchTargets(token: token)
        }
    }

    private static func fetchTargets(token: String) async throws -> [FastTarget] {
        var components = URLComponents(string: "https://api.fast.com/netflix/speedtest/v2")!
        components.queryItems = [
            URLQueryItem(name: "https", value: "true"),
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "urlCount", value: "5"),
        ]
        let (data, response) = try await session.data(from: components.url!)
        guard let http = response as? HTTPURLResponse else {
            throw FastComError.message("Fast.com から応答がありませんでした")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw FastComError.message("Fast.com のサーバー一覧取得に失敗しました（HTTP \(http.statusCode)）")
        }
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rawTargets = object?["targets"] as? [[String: Any]] ?? []
        let targets: [FastTarget] = rawTargets.compactMap { raw in
            guard let urlString = raw["url"] as? String,
                  let url = URL(string: urlString),
                  isFastTarget(url) else { return nil }
            let location = raw["location"] as? [String: Any]
            let label = [location?["city"] as? String, location?["country"] as? String]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
            return FastTarget(url: url, label: label.isEmpty ? "fast.com" : label)
        }
        guard !targets.isEmpty else {
            throw FastComError.message("Fast.com のサーバーが見つかりませんでした")
        }
        return targets
    }

    private static func scrapeToken() async throws -> String {
        let (pageData, _) = try await session.data(from: URL(string: "https://fast.com/")!)
        let html = String(decoding: pageData, as: UTF8.self)
        guard let bundle = firstMatch(in: html, pattern: #"app-[A-Za-z0-9_-]+\.js"#) else {
            throw FastComError.message("Fast.com のトークンを取得できませんでした")
        }
        let (scriptData, _) = try await session.data(
            from: URL(string: "https://fast.com/\(bundle)")!
        )
        let script = String(decoding: scriptData, as: UTF8.self)
        guard let token = firstMatch(in: script, pattern: #"token\s*:\s*"([^"]+)""#, group: 1) else {
            throw FastComError.message("Fast.com のトークンを取得できませんでした")
        }
        return token
    }

    private static func firstMatch(in text: String, pattern: String, group: Int = 0) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(
                in: text, range: NSRange(text.startIndex..., in: text)
              ),
              match.numberOfRanges > group,
              let range = Range(match.range(at: group), in: text) else {
            return nil
        }
        return String(text[range])
    }

    static func measurePing(target: FastTarget) async throws -> Double {
        var samples: [Double] = []
        var lastError: Error?
        for _ in 0..<5 {
            if Task.isCancelled { throw CancellationError() }
            var request = URLRequest(url: rangeURL(target.url, bytes: 0))
            request.httpMethod = "HEAD"
            request.timeoutInterval = 5
            let started = Date()
            do {
                let (_, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse,
                   (200..<300).contains(http.statusCode) {
                    samples.append(Date().timeIntervalSince(started) * 1000)
                } else if let http = response as? HTTPURLResponse {
                    lastError = FastComError.message("Ping に失敗しました（HTTP \(http.statusCode)）")
                }
            } catch {
                lastError = error
            }
        }
        guard let best = samples.min() else {
            throw lastError ?? FastComError.message("Ping に失敗しました")
        }
        return best
    }

    static func downloadOnce(
        target: FastTarget, counter: ByteCounter,
        engine: FastUploadEngine, deadline: Date
    ) async throws {
        var request = URLRequest(url: rangeURL(target.url, bytes: rangeBytes))
        request.timeoutInterval = 15
        let status = try await engine.download(request: request, counter: counter)
        guard (200..<300).contains(status) else {
            throw FastComError.message("ダウンロードに失敗しました（HTTP \(status)）")
        }
        _ = deadline
    }

    static func uploadOnce(
        target: FastTarget, counter: ByteCounter,
        engine: FastUploadEngine, deadline: Date
    ) async throws {
        var request = URLRequest(url: rangeURL(target.url, bytes: rangeBytes))
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 20
        let payload = uploadPayload
        let status = try await engine.upload(request: request, data: payload, counter: counter)
        guard (200..<300).contains(status) else {
            throw FastComError.message("アップロードに失敗しました（HTTP \(status)）")
        }
        _ = deadline
    }
}

extension URL {
    func appendingQueryItem(name: String, value: String) -> URL {
        var components = URLComponents(url: self, resolvingAgainstBaseURL: false)
        var items = components?.queryItems ?? []
        items.append(URLQueryItem(name: name, value: value))
        components?.queryItems = items
        return components?.url ?? self
    }
}

/// アップロード進捗（didSendBodyData）で実送信バイトを数える。
/// エラー応答の分は差し引く。
final class FastUploadEngine: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var continuations: [Int: CheckedContinuation<Int, Error>] = [:]
    private var lastSent: [Int: Int64] = [:]
    private var counted: [Int: Int64] = [:]
    private var counters: [Int: ByteCounter] = [:]
    private var tasks: [Int: URLSessionTask] = [:]
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    func upload(request: URLRequest, data: Data, counter: ByteCounter) async throws -> Int {
        try await withCheckedThrowingContinuation { continuation in
            let task = session.uploadTask(with: request, from: data)
            lock.lock()
            continuations[task.taskIdentifier] = continuation
            counters[task.taskIdentifier] = counter
            tasks[task.taskIdentifier] = task
            lock.unlock()
            task.resume()
        }
    }

    func download(request: URLRequest, counter: ByteCounter) async throws -> Int {
        try await withCheckedThrowingContinuation { continuation in
            let task = session.dataTask(with: request)
            lock.lock()
            continuations[task.taskIdentifier] = continuation
            counters[task.taskIdentifier] = counter
            tasks[task.taskIdentifier] = task
            lock.unlock()
            task.resume()
        }
    }

    func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        // エラー応答の本文は数えない
        if let http = response as? HTTPURLResponse,
           !(200..<300).contains(http.statusCode) {
            completionHandler(.cancel)
        } else {
            completionHandler(.allow)
        }
    }

    func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data
    ) {
        lock.lock()
        counted[dataTask.taskIdentifier, default: 0] += Int64(data.count)
        let counter = counters[dataTask.taskIdentifier]
        lock.unlock()
        counter?.add(Int64(data.count))
    }

    func cancelAll() {
        lock.lock()
        let current = Array(tasks.values)
        lock.unlock()
        current.forEach { $0.cancel() }
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64, totalBytesExpectedToSend: Int64
    ) {
        lock.lock()
        let previous = lastSent[task.taskIdentifier] ?? 0
        let delta = max(0, totalBytesSent - previous)
        lastSent[task.taskIdentifier] = totalBytesSent
        counted[task.taskIdentifier, default: 0] += delta
        let counter = counters[task.taskIdentifier]
        lock.unlock()
        counter?.add(delta)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        lock.lock()
        let continuation = continuations.removeValue(forKey: task.taskIdentifier)
        let counter = counters.removeValue(forKey: task.taskIdentifier)
        let sent = counted.removeValue(forKey: task.taskIdentifier) ?? 0
        lastSent.removeValue(forKey: task.taskIdentifier)
        tasks.removeValue(forKey: task.taskIdentifier)
        lock.unlock()

        let status = (task.response as? HTTPURLResponse)?.statusCode ?? -1
        if let error {
            // 中止・失敗の分は数えない。ただし計測終了時の中止でも
            // 送信済み分まで消すと過小になるため、HTTP応答が無い
            // 失敗だけ差し引く（拡張の onabort と同じ扱い）。
            if (error as NSError).code != NSURLErrorCancelled {
                counter?.add(-sent)
            }
            continuation?.resume(throwing: error)
        } else {
            if !(200..<300).contains(status) {
                counter?.add(-sent)
            }
            continuation?.resume(returning: status)
        }
    }
}
